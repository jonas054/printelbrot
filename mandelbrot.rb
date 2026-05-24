# frozen_string_literal: true

require 'gosu' # draw_rect()
require 'inline'
require 'rainbow'

NR_OF_THREADS = 5
SCALE = 1
UPDATES_BETWEEN_CALCULATIONS = 8
ZOOM_FACTOR = 0.6
MAX_EXPONENT = 5

system "gcc -pthread -O2 -c mandelbrot.c"

# Mandelbrot set viewer
class Mandelbrot < Gosu::Window
  def initialize
    super((1920.0 / SCALE).round, (1080.0 / SCALE).round, fullscreen: true)
    @x_offset = -0.1630677793 # -0.2349932
    @y_offset = 1.0261700759 # 0.8281560
    @max = 100
    @size = 8
    @updates_left_before_calc = 0
  end

  def update
    start = Time.now
    if @updates_left_before_calc < 2
      wait_for_calculation if @threads
      start_new_calculation
      @updates_left_before_calc = UPDATES_BETWEEN_CALCULATIONS
      puts Rainbow("calculate: #{Time.now - start}").green
      puts "X:#{@x_offset} Y:#{@y_offset} S:#{@size} M:#{@max.to_i}"
    else
      @updates_left_before_calc -= 1
      zoom_in if @last_result
      puts Rainbow("zoom: #{Time.now - start}").yellow
    end
  end

  def draw
    return unless @result_to_draw

    start = Time.now
    @result_to_draw.each_with_index { |row, y| draw_row(row, y) }
    puts Rainbow("draw: #{Time.now - start}").cyan
  end

  private

  def draw_row(row, y)
    x = 0
    while x < width
      value = row[x]
      x1 = x + 1
      x1 += 1 while x1 < width && row[x1] == value
      draw_rect(x, y, x1 - x, 1, color_of(value))
      x = x1
    end
  end

  def wait_for_calculation
    @threads.each(&:join)
    @result_to_draw = @last_result = @current_result
    @size *= ZOOM_FACTOR
    @max = @max / ZOOM_FACTOR**(1.0 / MAX_EXPONENT)
  end

  def start_new_calculation
    @current_result = Array.new(height) { [nil] * width }
    @threads = NR_OF_THREADS.times.map do |ix|
      Thread.new(ix) { |i| executor(i, @size, @x_offset, @y_offset, @max) }
    end
  end

  def zoom_in
    zoom =
      ZOOM_FACTOR**(1 - @updates_left_before_calc.to_f / UPDATES_BETWEEN_CALCULATIONS)
    margin = (1 - zoom) / 2
    y_offset = height * margin
    x_offset = width * margin
    @result_to_draw = Array.new(height) { [nil] * width }
    (0...height).each do |y|
      copy_zoomed(@result_to_draw[y], @last_result[y_offset + y * zoom], x_offset, zoom)
    end
  end

  def color_of(value)
    if value >= @max
      Gosu::Color::BLACK
    else
      Gosu::Color.from_hsv((3 * 360 * value / @max) % 360,
                           1.0,
                           0.5 - 1.0 * value / @max / 2)
    end
  end

  def executor(index, size, x_offset, y_offset, max)
    height.times do |row|
      y = coordinate(0.6, row, height, y_offset, size)
      col = index
      while col < width
        x = coordinate(1.0, col, width, -x_offset, size)
        @current_result[row][col] = iterations(x, y, max)
        col += NR_OF_THREADS
      end
    end
  end

  def coordinate(scale, pos, full, offset, size)
    size * scale * (pos - full / 2.0) / full - offset
  end

  inline { |builder| DATA.read.split('//---').each { |code| builder.c(code.gsub('NR_OF_THREADS', NR_OF_THREADS.to_s)) } }
end

Mandelbrot.new.show

__END__

long iterations(double x, double y, int max) {
  int count = 0;
  double zr = 0, zi = 0, zr2 = 0, zi2 = 0;
  for (; zr2 + zi2 < 4.0 && count < max; ++count) {
    zi = 2 * zr * zi + y;
    zr = zr2 - zi2 + x;
    zr2 = zr * zr;
    zi2 = zi * zi;
  }
  return count;
}

//---

void copy_zoomed(VALUE dest, VALUE src, VALUE x_offset, VALUE zoom) {
  long d_len = RARRAY(dest)->as.heap.len;
  const VALUE* s_arr = RARRAY(src)->as.heap.ptr;
  VALUE* d_arr = (VALUE*) RARRAY(dest)->as.heap.ptr;
  for (int i = 0; i < d_len; i++) {
    int x = i * NUM2DBL(zoom);
    d_arr[i] = s_arr[NUM2INT(x_offset) + x];
  }
}

//---

static double coordinate(double size, double scale, int pos, int full, double offset) {
  return size * scale * (pos - full / 2.0) / full - offset;
}

static void* executor(void* ptr) {
  long index = (long) ptr;
  for (int row = 0; row < 1080; ++row) {
    double y = coordinate(size, 0.6, row, 1080, y_offset);
    for (int col = index; col < 1920; col += NR_OF_THREADS) {
      double x = coordinate(size, 1.0, col, 1920, -x_offset);
      result[row][col] = (iterations(x, y) - 1) * NR_OF_COLORS / max;
    }
  }
  return 0;
}

void calculate() {
  pthread_t threads[NR_OF_THREADS];
  for (long t = 0; t < NR_OF_THREADS; ++t) {
    if (pthread_create(&threads[t], NULL, executor, (void*) t)) {
      fprintf(stderr, "Error creating thread\n");
      return;
    }
  }
  for (long t = 0; t < NR_OF_THREADS; ++t) {
    if (pthread_join(threads[t], NULL)) {
      fprintf(stderr, "Error joining thread\n");
      return;
    }
  }
}

