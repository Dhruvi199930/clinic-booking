threads_count = ENV.fetch("RAILS_MAX_THREADS", 3)
threads threads_count, threads_count

port ENV.fetch("PORT", 3000)

# One process, no forked workers. Render sets WEB_CONCURRENCY, which would put
# Puma in cluster mode; that doubles memory on a 512 MB instance and breaks
# Solid Queue's async (threaded) mode below.
workers 0

plugin :tmp_restart

# Background jobs run inside the web process. Render's free plan has 512 MB of
# memory, which isn't enough for Solid Queue's default forked worker processes,
# so they run as threads instead.
if ENV["SOLID_QUEUE_IN_PUMA"]
  plugin :solid_queue
  solid_queue_mode :async
end
