require 'gosu' # draw_rect()
require 'inline'

SCALE = 1
ZOOM_FACTOR = 0.6
MAX_EXPONENT = 4
X_OFFSET = -0.1630677793 # -0.2349932
Y_OFFSET = 1.0261700759 # 0.8281560

# Mandelbrot set viewer
class Mandelbrot < Gosu::Window
  def initialize
    super((1920.0 / SCALE).round, (1080.0 / SCALE).round, fullscreen: true)
    @max = 100
    @size = 8
  end

  def update
    @turn = start = Time.now
    @size *= ZOOM_FACTOR
    exit if @size < 1e-10

    @max = @max / ZOOM_FACTOR**(1.0 / MAX_EXPONENT)
    executor
    puts "Update: #{Time.now - start}"
  end

  def draw
    start = Time.now
    @current_result&.each_with_index { |row, y| draw_row(row, y) }
    puts "Draw: #{Time.now - start}, turn: #{Time.now - @turn}"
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

  def color_of(value)
    if value >= @max
      Gosu::Color::BLACK
    else
      Gosu::Color.from_hsv((3 * 360 * value / @max) % 360,
                           1.0,
                           0.5 - 1.0 * value / @max / 2)
    end
  end

  def executor
    @current_result = Array.new(height) { [nil] * width }
    height.times do |row|
      y = coordinate(0.6, row, height, Y_OFFSET)
      width.times do |col|
        x = coordinate(1.0, col, width, -X_OFFSET)
        @current_result[row][col] = iterations(x, y, @max)
      end
    end
  end

  def coordinate(scale, pos, full, offset)
    @size * scale * (pos - full / 2.0) / full - offset
  end

  inline { |builder| builder.c(<<~C) }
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
  C
end

Mandelbrot.new.show
