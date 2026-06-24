VALUE parallel_iterations(VALUE self,
			  VALUE width_value,
			  VALUE height_value,
			  VALUE max_value,
			  VALUE size_value,
			  VALUE x_offset_value,
			  VALUE y_offset_value,
			  VALUE thread_count_value) {
  long width = NUM2LONG(width_value);
  long height = NUM2LONG(height_value);
  long max = NUM2LONG(max_value);
  double size = NUM2DBL(size_value);
  double x_offset = NUM2DBL(x_offset_value);
  double y_offset = NUM2DBL(y_offset_value);
  long thread_count = NUM2LONG(thread_count_value);

  if (width <= 0) {
    rb_raise(rb_eArgError, "width must be positive");
  }
  if (height <= 0) {
    rb_raise(rb_eArgError, "height must be positive");
  }
  if (max <= 0) {
    rb_raise(rb_eArgError, "max must be positive");
  }
  if (thread_count <= 0) {
    rb_raise(rb_eArgError, "thread count must be positive");
  }

  if (thread_count > width) {
    thread_count = width;
  }

  size_t pixel_count = (size_t)width * (size_t)height;
  if ((size_t)width != 0 && pixel_count / (size_t)width != (size_t)height) {
    rb_raise(rb_eArgError, "image dimensions are too large");
  }

  long *result = (long *)malloc(pixel_count * sizeof(long));
  if (result == NULL) {
    rb_memerror();
  }

  mandelbrot_context_t context = {
    .size = size,
    .x_offset = x_offset,
    .y_offset = y_offset,
    .max = max,
    .width = width,
    .height = height,
    .thread_count = thread_count,
    .result = result,
    .error_kind = MANDELBROT_OK,
    .error_code = 0
  };

  rb_thread_call_without_gvl(mandelbrot_calculate, &context, NULL, NULL);

  if (context.error_kind != MANDELBROT_OK) {
    free(result);
    switch (context.error_kind) {
    case MANDELBROT_ALLOC_ERROR:
      rb_memerror();
    case MANDELBROT_CREATE_ERROR:
      rb_raise(rb_eRuntimeError, "pthread_create failed: %s",
	       strerror(context.error_code));
    case MANDELBROT_JOIN_ERROR:
      rb_raise(rb_eRuntimeError, "pthread_join failed: %s",
	       strerror(context.error_code));
    default:
      rb_raise(rb_eRuntimeError, "mandelbrot calculation failed");
    }
  }

  VALUE rows = rb_ary_new_capa(height);
  for (long row = 0; row < height; ++row) {
    VALUE cols = rb_ary_new_capa(width);
    long row_offset = row * width;

    for (long col = 0; col < width; ++col) {
      rb_ary_push(cols, LONG2NUM(result[row_offset + col]));
    }

    rb_ary_push(rows, cols);
  }

  free(result);
  return rows;
}
