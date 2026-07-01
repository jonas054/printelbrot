#include "pthread.h"
#include "stdlib.h"
#include "string.h"

long mandelbrot_iterations(double x, double y, long max);

double mandelbrot_coordinate(double size,
			     double scale,
			     long pos,
			     long full,
			     double offset);
