/*
 * pika-init - PID 1 for Pika Linux
 *
 * Small, static-friendly init. No dependencies beyond libc.
 *
 * Responsibilities:
 *   - mount proc, sysfs, devtmpfs (tolerating automount), tmpfs /run + /tmp
 *   - set hostname from /etc/hostname (default "pika")
 *   - print banner / /etc/motd
 *   - run /etc/init.d/rcS, or /etc/init.d/S* scripts in lexical order
 *   - spawn a login shell (/bin/sh -l) on /dev/console and respawn it
 *   - reap zombies (SIGCHLD)
 *   - SIGTERM -> poweroff, SIGINT (Ctrl-Alt-Del) -> reboot
 *   - control FIFO at /run/pika-init.fifo: write "reboot" or "poweroff"
 *     (used by the reboot/poweroff helper scripts / shell aliases)
 *
 * If not PID 1 it still runs (useful for testing) but skips reboot(2)
 * and just exits on shutdown requests.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mount.h>
#include <sys/reboot.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <sys/ioctl.h>
#include <unistd.h>
#include <dirent.h>
#include <limits.h>

#ifndef RB_POWER_OFF
# define RB_POWER_OFF 0x4321fedc
#endif

static volatile sig_atomic_t want_reboot = 0;
static volatile sig_atomic_t want_poweroff = 0;
static pid_t shell_pids[2] = { -1, -1 };
static const char *shell_ttys[2] = { "/dev/console", "/dev/tty1" };

static void logmsg(const char *fmt, ...)
{
    va_list ap;
    fputs("[pika-init] ", stdout);
    va_start(ap, fmt);
    vfprintf(stdout, fmt, ap);
    va_end(ap);
    fputc('\n', stdout);
    fflush(stdout);
}

static void on_sigterm(int sig) { (void)sig; want_poweroff = 1; }
static void on_sigint(int sig)  { (void)sig; want_reboot = 1; }
static void on_sigchld(int sig) { (void)sig; /* reaped in main loop */ }

static void do_mount(const char *src, const char *tgt, const char *type,
                     unsigned long flags, const char *data)
{
    mkdir(tgt, 0755); /* may already exist */
    if (mount(src, tgt, type, flags, data) != 0) {
        if (errno == EBUSY)
            logmsg("%s already mounted, skipping", tgt);
        else
            logmsg("warning: mount %s on %s failed: %s",
                   type, tgt, strerror(errno));
    }
}

static void setup_mounts(void)
{
    do_mount("proc",     "/proc", "proc",     MS_NOSUID|MS_NOEXEC|MS_NODEV, NULL);
    do_mount("sysfs",    "/sys",  "sysfs",    MS_NOSUID|MS_NOEXEC|MS_NODEV, NULL);
    /* Kernel may automount devtmpfs (CONFIG_DEVTMPFS_MOUNT); EBUSY is fine. */
    do_mount("devtmpfs", "/dev",  "devtmpfs", MS_NOSUID, "mode=0755");
    do_mount("tmpfs",    "/run",  "tmpfs",    MS_NOSUID|MS_NODEV, "mode=0755");
    do_mount("tmpfs",    "/tmp",  "tmpfs",    MS_NOSUID|MS_NODEV, "mode=1777");
    chmod("/tmp", 01777);
    /* devpts for pseudo-terminals, if the kernel has it */
    mkdir("/dev/pts", 0755);
    do_mount("devpts",   "/dev/pts", "devpts", MS_NOSUID|MS_NOEXEC, "gid=5,mode=0620");
    mkdir("/dev/shm", 01777);
    do_mount("tmpfs",    "/dev/shm", "tmpfs", MS_NOSUID|MS_NODEV|MS_NOEXEC, "mode=1777");
}

static void setup_hostname(void)
{
    char buf[128] = "pika";
    FILE *f = fopen("/etc/hostname", "r");
    if (f) {
        if (fgets(buf, sizeof(buf), f)) {
            buf[strcspn(buf, " \t\r\n")] = '\0';
            if (!buf[0]) strcpy(buf, "pika");
        }
        fclose(f);
    }
    if (sethostname(buf, strlen(buf)) != 0)
        logmsg("warning: sethostname(%s): %s", buf, strerror(errno));
}

static void print_file(const char *path)
{
    FILE *f = fopen(path, "r");
    if (!f) return;
    char buf[512];
    size_t n;
    while ((n = fread(buf, 1, sizeof(buf), f)) > 0)
        fwrite(buf, 1, n, stdout);
    fclose(f);
    fflush(stdout);
}

static void print_banner(void)
{
    puts("");
    puts("  /\\_/\\   Pika Linux 0.1.1");
    puts(" ( o.o )  tiny, friendly, yours");
    puts("  > ^ <");
    puts("");
    print_file("/etc/motd");
}

/* Run a command, wait for it, return exit status or -1. */
static int run_wait(const char *path, char *const argv[])
{
    pid_t pid = fork();
    if (pid < 0) { logmsg("fork: %s", strerror(errno)); return -1; }
    if (pid == 0) {
        /* Child: restore default signals, own session not needed for rc. */
        signal(SIGTERM, SIG_DFL);
        signal(SIGINT, SIG_DFL);
        signal(SIGCHLD, SIG_DFL);
        execv(path, argv);
        /* Fall back to /bin/sh <path> if exec fails (no shebang / no +x) */
        char *sh_argv[] = { (char *)"/bin/sh", (char *)path, NULL };
        execv("/bin/sh", sh_argv);
        _exit(127);
    }
    int status = 0;
    while (waitpid(pid, &status, 0) < 0) {
        if (errno != EINTR) return -1;
        if (want_reboot || want_poweroff) return -1;
    }
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
}

static int cmp_str(const void *a, const void *b)
{
    return strcmp(*(char *const *)a, *(char *const *)b);
}

static void run_rc(void)
{
    if (access("/etc/init.d/rcS", X_OK) == 0 || access("/etc/init.d/rcS", R_OK) == 0) {
        char *argv[] = { (char *)"/etc/init.d/rcS", NULL };
        logmsg("running /etc/init.d/rcS");
        run_wait("/etc/init.d/rcS", argv);
        return;
    }
    /* Fallback: /etc/init.d/S* in lexical order */
    DIR *d = opendir("/etc/init.d");
    if (!d) return;
    char **names = NULL;
    size_t count = 0, cap = 0;
    struct dirent *e;
    while ((e = readdir(d)) != NULL) {
        if (e->d_name[0] != 'S') continue;
        if (count == cap) {
            cap = cap ? cap * 2 : 16;
            names = realloc(names, cap * sizeof(*names));
            if (!names) break;
        }
        names[count++] = strdup(e->d_name);
    }
    closedir(d);
    qsort(names, count, sizeof(*names), cmp_str);
    for (size_t i = 0; i < count; i++) {
        char path[PATH_MAX];
        snprintf(path, sizeof(path), "/etc/init.d/%s", names[i]);
        char *argv[] = { path, NULL };
        logmsg("running %s", path);
        run_wait(path, argv);
        free(names[i]);
    }
    free(names);
}

static pid_t spawn_shell(const char *tty)
{
    pid_t pid = fork();
    if (pid < 0) { logmsg("fork shell: %s", strerror(errno)); return -1; }
    if (pid == 0) {
        setsid();
        /* Attach to the console if we can; inherit otherwise. */
        int fd = open(tty, O_RDWR);
        if (fd >= 0) {
            ioctl(fd, TIOCSCTTY, 0);
            dup2(fd, STDIN_FILENO);
            dup2(fd, STDOUT_FILENO);
            dup2(fd, STDERR_FILENO);
            if (fd > STDERR_FILENO) close(fd);
        }
        signal(SIGTERM, SIG_DFL);
        signal(SIGINT, SIG_DFL);
        signal(SIGCHLD, SIG_DFL);
        signal(SIGHUP, SIG_DFL);
        setenv("HOME", "/root", 1);
        setenv("TERM", getenv("TERM") ? getenv("TERM") : "linux", 1);
        setenv("PATH", "/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin", 1);
        char *argv[] = { (char *)"/bin/sh", (char *)"-l", NULL };
        execv("/bin/sh", argv);
        fprintf(stderr, "[pika-init] cannot exec /bin/sh: %s\n", strerror(errno));
        _exit(127);
    }
    return pid;
}

static void sync_and_shutdown(int reboot_flag)
{
    logmsg("%s requested, syncing filesystems...", reboot_flag ? "reboot" : "poweroff");
    for (int i = 0; i < 2; i++) if (shell_pids[i] > 0) kill(shell_pids[i], SIGTERM);
    sync();
    if (getpid() != 1) {
        logmsg("not PID 1, exiting instead of calling reboot(2)");
        exit(0);
    }
    /* Best-effort unmount of the obvious ones; kernel handles the rest. */
    umount("/tmp"); umount("/run");
    reboot(reboot_flag ? RB_AUTOBOOT : RB_POWER_OFF);
    /* If reboot(2) returns, fall through to halt loop. */
    logmsg("reboot(2) failed: %s", strerror(errno));
    for (;;) pause();
}

int main(void)
{
    /* PID 1 ignores signals by default; install handlers explicitly. */
    struct sigaction sa;
    memset(&sa, 0, sizeof(sa));
    sigemptyset(&sa.sa_mask);

    sa.sa_handler = on_sigterm; sigaction(SIGTERM, &sa, NULL);
    sa.sa_handler = on_sigint;  sigaction(SIGINT, &sa, NULL);
    sa.sa_handler = on_sigchld; sigaction(SIGCHLD, &sa, NULL);
    signal(SIGHUP, SIG_IGN);
    signal(SIGPIPE, SIG_IGN);

    if (getpid() == 1) {
        setup_mounts();
        setup_hostname();
    } else {
        logmsg("warning: not PID 1 (pid=%d), skipping mounts/hostname", (int)getpid());
    }

    /* Control FIFO: echo reboot|poweroff > /run/pika-init.fifo */
    const char *fifo = "/run/pika-init.fifo";
    unlink(fifo);
    int fifo_fd = -1;
    if (mkfifo(fifo, 0600) == 0) {
        /* O_RDWR so open never blocks and we never see EOF. */
        fifo_fd = open(fifo, O_RDWR | O_NONBLOCK);
    } else if (getpid() == 1) {
        logmsg("warning: mkfifo %s: %s", fifo, strerror(errno));
    }

    print_banner();
    if (getpid() == 1)
        run_rc();

    logmsg("starting login shells on console and tty1");
    shell_pids[0] = spawn_shell(shell_ttys[0]);
    if (getpid() == 1)
        shell_pids[1] = spawn_shell(shell_ttys[1]);

    for (;;) {
        if (want_reboot)   sync_and_shutdown(1);
        if (want_poweroff) sync_and_shutdown(0);

        /* Poll FIFO + reap children; sleep briefly between checks.
         * Simple and robust for a tiny init: no select() bookkeeping. */
        if (fifo_fd >= 0) {
            char buf[64];
            ssize_t n = read(fifo_fd, buf, sizeof(buf) - 1);
            if (n > 0) {
                buf[n] = '\0';
                if (strstr(buf, "reboot"))   want_reboot = 1;
                if (strstr(buf, "poweroff") || strstr(buf, "halt") ||
                    strstr(buf, "shutdown")) want_poweroff = 1;
            }
        }

        int status;
        pid_t pid;
        while ((pid = waitpid(-1, &status, WNOHANG)) > 0) {
            for (int i = 0; i < 2; i++)
                if (pid == shell_pids[i]) shell_pids[i] = -1;
            /* all other children are zombies we simply reap */
        }
        if (!want_reboot && !want_poweroff) {
            for (int i = 0; i < 2; i++) {
                if (shell_pids[i] < 0 && (i == 0 || getpid() == 1)) {
                    logmsg("shell on %s exited, respawning", shell_ttys[i]);
                    sleep(1);
                    shell_pids[i] = spawn_shell(shell_ttys[i]);
                    if (shell_pids[i] < 0) sleep(5);
                }
            }
        }
        usleep(100000); /* 100 ms */
    }
    return 0;
}
