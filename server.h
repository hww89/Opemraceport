/* Minimal loopback-only static file server (GET/HEAD, byte ranges). */
int server_start(const char *root, int port);   /* (re)starts the listener; 0 on success */
