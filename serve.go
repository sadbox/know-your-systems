package main

// kys serve: the website and its PDFs on this computer, rebuilt whenever a source file is saved.
// A way to see a change, not a way to host the site: knowyoursystems.org is the static files
// kys site writes.

import (
	"context"
	"errors"
	"io/fs"
	"log"
	"net/http"
	"os"
	"os/signal"
	"path/filepath"
	"strings"
	"syscall"
	"time"
)

// watched is everything a build reads from the checkout.
var watched = []string{"pages", "shared", "typst", "templates", "assets", "EDITION"}

// serve builds the site, serves dir at addr, and rebuilds when a watched file changes. A build
// that fails (a page that no longer fits, a mistake in a page file) is reported and the last
// good build stays up.
func (b *builder) serve(addr, dir string, build func() error) error {
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return err
	}
	rebuild := func() {
		start := time.Now()
		if err := build(); err != nil {
			log.Printf("\nnot rebuilt:\n%v\nfix it and save again; the last good build is still being served", err)
			return
		}
		log.Printf("built in %.1fs", time.Since(start).Seconds())
	}
	last := stamp()
	rebuild()
	b.quiet = true // the first build shows the spare-room and toner tables; rebuilds say only what went wrong

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	go func() {
		tick := time.NewTicker(500 * time.Millisecond)
		defer tick.Stop()
		for {
			select {
			case <-ctx.Done():
				return
			case <-tick.C:
				now := stamp()
				if now == last {
					continue
				}
				// An editor may write a file in several steps: wait until it has stopped changing.
				for {
					time.Sleep(200 * time.Millisecond)
					if again := stamp(); again == now {
						break
					} else {
						now = again
					}
				}
				last = now
				rebuild()
			}
		}
	}()

	files := http.FileServer(http.Dir(dir))
	srv := &http.Server{
		Addr:              addr,
		ReadHeaderTimeout: 10 * time.Second,
		Handler: http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Cache-Control", "no-store") // a refresh always shows the newest build
			files.ServeHTTP(w, r)
		}),
	}
	go func() {
		<-ctx.Done()
		shut, cancel := context.WithTimeout(context.Background(), 3*time.Second)
		defer cancel()
		_ = srv.Shutdown(shut)
	}()
	host := addr
	if strings.HasPrefix(host, "0.0.0.0:") || strings.HasPrefix(host, ":") {
		host = "localhost:" + host[strings.LastIndex(host, ":")+1:]
	}
	log.Printf("serving http://%s/ (the print kit: http://%s/%s/). Save a file to rebuild; Ctrl-C to stop.", host, host, kitPath)
	if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
		return err
	}
	return nil
}

// stamp changes whenever a watched file is added, removed or saved: the newest change time and
// the number of files.
func stamp() [2]int64 {
	var s [2]int64
	for _, root := range watched {
		_ = filepath.WalkDir(root, func(_ string, d fs.DirEntry, err error) error {
			if err != nil {
				return nil
			}
			if info, err := d.Info(); err == nil && !d.IsDir() {
				s[1]++
				if t := info.ModTime().UnixNano(); t > s[0] {
					s[0] = t
				}
			}
			return nil
		})
	}
	return s
}
