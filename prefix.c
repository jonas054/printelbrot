typedef struct {
  double size;
  double x_offset;
  double y_offset;
  long max;
  long width;
  long height;
  long thread_count;
  long *result;
  int error_kind;
  int error_code;
} mandelbrot_context_t;

typedef struct {
  mandelbrot_context_t *context;
  long thread_index;
} mandelbrot_worker_t;

enum {
  MANDELBROT_OK = 0,
  MANDELBROT_ALLOC_ERROR = 1,
  MANDELBROT_CREATE_ERROR = 2,
  MANDELBROT_JOIN_ERROR = 3
};

// The central algorithm. Calculate z <- z² + c until z starts to grow
// exponentially, which is when |z| >= 2. Return the number of iterations
// until we reach that point, or max if we break early.
long mandelbrot_iterations(double x, double y, long max) {
  int count = 0;
  // The real and imaginary parts of z: zr and zi. Calulating the squares zr2
  // and zi2 one time per loop is both an optimization and a convenience.
  double zr = 0, zi = 0, zr2 = 0, zi2 = 0;
  for (; zr2 + zi2 < 4.0 && count < max; ++count) {
    // (a+b)² = a² + 2ab + b², so... (zr+zi)² = zr² + 2 * zr * zi + zi²
    // The new zr and zi will be the real and imaginary parts of that result.
    zi = 2 * zr * zi + y;
    zr = zr2 - zi2 + x;
    zr2 = zr * zr;
    zi2 = zi * zi;
  }
  return count;
}

// Convert a position (pos) on the screen (full), either horizontally or
// verically, into a floating point number, which is the real or imaginary
// number the position represents. The scale factor is to compensate for the
// non-square-ness of the pixels.
double mandelbrot_coordinate(double size,
			     double scale,
			     long pos,
			     long full,
			     double offset) {
  return size * scale * (pos - full / 2.0) / full - offset;
}

static void *mandelbrot_executor(void *ptr) {
  mandelbrot_worker_t *worker = (mandelbrot_worker_t *)ptr;
  mandelbrot_context_t *context = worker->context;

  for (long row = 0; row < context->height; ++row) {
    double y = mandelbrot_coordinate(context->size, 0.6, row, context->height, context->y_offset);
    long row_offset = row * context->width;

    for (long col = worker->thread_index; col < context->width; col += context->thread_count) {
      double x = mandelbrot_coordinate(context->size, 1.0, col, context->width, -context->x_offset);
      context->result[row_offset + col] = mandelbrot_iterations(x, y, context->max);
    }
  }

  return NULL;
}

static void *mandelbrot_calculate(void *ptr) {
  mandelbrot_context_t *context = (mandelbrot_context_t *)ptr;
  pthread_t *threads = (pthread_t *)malloc((size_t)context->thread_count * sizeof(pthread_t));
  mandelbrot_worker_t *workers =
    (mandelbrot_worker_t *)malloc((size_t)context->thread_count * sizeof(mandelbrot_worker_t));
  long created = 0;

  if (threads == NULL || workers == NULL) {
    context->error_kind = MANDELBROT_ALLOC_ERROR;
    free(threads);
    free(workers);
    return NULL;
  }

  for (long thread_index = 0; thread_index < context->thread_count; ++thread_index) {
    workers[thread_index].context = context;
    workers[thread_index].thread_index = thread_index;

    int error = pthread_create(&threads[thread_index], NULL, mandelbrot_executor,
			       &workers[thread_index]);
    if (error != 0) {
      context->error_kind = MANDELBROT_CREATE_ERROR;
      context->error_code = error;
      break;
    }

    created += 1;
  }

  for (long thread_index = 0; thread_index < created; ++thread_index) {
    int error = pthread_join(threads[thread_index], NULL);
    if (error != 0 && context->error_kind == MANDELBROT_OK) {
      context->error_kind = MANDELBROT_JOIN_ERROR;
      context->error_code = error;
    }
  }

  free(threads);
  free(workers);
  return NULL;
}
