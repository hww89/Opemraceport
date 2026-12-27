#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <pthread.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <unistd.h>
#include "server.h"

static char g_root[2048];
static int g_listener = -1;
static volatile int g_generation = 0;

static const char *mime(const char *p) {
    static const char *t[][2] = {{".html","text/html; charset=utf-8"},{".js","text/javascript; charset=utf-8"},
        {".mjs","text/javascript; charset=utf-8"},{".json","application/json"},{".css","text/css"},{".png","image/png"},
        {".jpg","image/jpeg"},{".jpeg","image/jpeg"},{".webp","image/webp"},{".svg","image/svg+xml"},{".gif","image/gif"},
        {".glb","model/gltf-binary"},{".gltf","model/gltf+json"},{".wav","audio/wav"},{".mp3","audio/mpeg"},
        {".ogg","audio/ogg"},{".m4a","audio/mp4"},{".mp4","video/mp4"},{".wasm","application/wasm"},{".txt","text/plain"}};
    const char *e = strrchr(p, '.');
    if (e) for (size_t i = 0; i < sizeof t / sizeof *t; i++) if (!strcasecmp(e, t[i][0])) return t[i][1];
    return "application/octet-stream";
}

static int send_all(int fd, const char *b, size_t n) {
    while (n) {
        ssize_t w = send(fd, b, n, 0);
        if (w < 0 && errno == EINTR) continue;
        if (w <= 0) return -1;
        b += w; n -= (size_t)w;
    }
    return 0;
}

static void status(int fd, const char *s) {
    char h[256];
    int n = snprintf(h, sizeof h, "HTTP/1.1 %s\r\nContent-Length: 0\r\nConnection: close\r\n\r\n", s);
    send_all(fd, h, (size_t)n);
}

static int hexv(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    c |= 32;
    return (c >= 'a' && c <= 'f') ? c - 'a' + 10 : -1;
}

static void *serve(void *arg) {
    int fd = (int)(long)arg;
    char req[8192], path[2048], full[4200], head[512], buf[65536];
    size_t len = 0;
    req[0] = 0;
    while (!strstr(req, "\r\n\r\n")) {
        ssize_t r = recv(fd, req + len, sizeof req - 1 - len, 0);
        if (r <= 0) goto done;
        len += (size_t)r; req[len] = 0;
        if (len >= sizeof req - 1) { status(fd, "431 Too Large"); goto done; }
    }
    int is_head = !strncmp(req, "HEAD ", 5);
    if (!is_head && strncmp(req, "GET ", 4)) { status(fd, "405 Method Not Allowed"); goto done; }
    /* a page of another origin (DNS rebinding) must not read through us */
    if (!strcasestr(req, "\r\nHost: 127.0.0.1:")) { status(fd, "403 Forbidden"); goto done; }
    const char *s = strchr(req, ' ') + 1;
    size_t o = 0;
    while (*s && *s != ' ' && *s != '?' && *s != '#' && *s != '\r' && o < sizeof path - 16) {
        if (*s == '%' && hexv(s[1]) >= 0 && hexv(s[2]) >= 0) { path[o++] = (char)(hexv(s[1]) * 16 + hexv(s[2])); s += 3; }
        else path[o++] = *s++;
    }
    path[o] = 0;
    if (path[0] != '/' || strstr(path, "/..") || strlen(path) != o) { status(fd, "403 Forbidden"); goto done; }
    if (path[o - 1] == '/') strcat(path, "index.html");
    snprintf(full, sizeof full, "%s%s", g_root, path);
    int f = open(full, O_RDONLY);
    struct stat st;
    if (f < 0 || fstat(f, &st) || !S_ISREG(st.st_mode)) { if (f >= 0) close(f); status(fd, "404 Not Found"); goto done; }
    long long size = st.st_size, a = 0, b = size - 1;
    int partial = 0;
    char *range = strcasestr(req, "\r\nRange: bytes=");
    if (range) {
        range += 15;
        char *end;
        if (*range == '-') { long long n = strtoll(range + 1, NULL, 10); a = n < size ? size - n : 0; }
        else { a = strtoll(range, &end, 10); if (*end == '-' && end[1] >= '0' && end[1] <= '9') b = strtoll(end + 1, NULL, 10); }
        if (b >= size) b = size - 1;
        if (a > b) { close(f); status(fd, "416 Range Not Satisfiable"); goto done; }
        partial = 1;
    }
    int n = snprintf(head, sizeof head, "HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %lld\r\nAccept-Ranges: bytes\r\n"
                     "Cache-Control: no-cache\r\nConnection: close\r\n", partial ? "206 Partial Content" : "200 OK", mime(full), b - a + 1);
    if (partial) n += snprintf(head + n, sizeof head - n, "Content-Range: bytes %lld-%lld/%lld\r\n", a, b, size);
    n += snprintf(head + n, sizeof head - n, "\r\n");
    if (!send_all(fd, head, (size_t)n) && !is_head && lseek(f, a, SEEK_SET) >= 0) {
        long long left = b - a + 1;
        while (left > 0) {
            ssize_t r = read(f, buf, left < (long long)sizeof buf ? (size_t)left : sizeof buf);
            if (r <= 0 || send_all(fd, buf, (size_t)r)) break;
            left -= r;
        }
    }
    close(f);
done:
    close(fd);
    return NULL;
}

static void *accept_loop(void *arg) {
    int generation = (int)(long)arg, listener = g_listener;
    while (generation == g_generation) {
        int c = accept(listener, NULL, NULL);
        if (c < 0) { if (errno == EINTR || errno == ECONNABORTED) continue; if (errno == EMFILE) { usleep(50000); continue; } break; }
#ifdef SO_NOSIGPIPE
        int one = 1; setsockopt(c, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof one);
#endif
        struct timeval tv = {30, 0};
        setsockopt(c, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv);
        pthread_t t;
        if (pthread_create(&t, NULL, serve, (void *)(long)c)) close(c); else pthread_detach(t);
    }
    return NULL;
}

int server_start(const char *root, int port) {
    signal(SIGPIPE, SIG_IGN);
    snprintf(g_root, sizeof g_root, "%s", root);
    int generation = ++g_generation;
    if (g_listener >= 0) { shutdown(g_listener, SHUT_RDWR); close(g_listener); g_listener = -1; }
    int s = socket(AF_INET, SOCK_STREAM, 0), one = 1;
    if (s < 0) return -1;
    setsockopt(s, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
    struct sockaddr_in a;
    memset(&a, 0, sizeof a);
    a.sin_family = AF_INET; a.sin_port = htons((unsigned short)port); a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    if (bind(s, (struct sockaddr *)&a, sizeof a) || listen(s, 64)) { close(s); return -1; }
    g_listener = s;
    pthread_t t;
    if (pthread_create(&t, NULL, accept_loop, (void *)(long)generation)) return -1;
    pthread_detach(t);
    return 0;
}
