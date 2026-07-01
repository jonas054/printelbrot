require 'gosu' # draw_rect()
require 'etc'
require 'inline'

SCALE = 1
ZOOM_FACTOR = 0.6
MAX_EXPONENT = 4
THREAD_COUNT = [Etc.nprocessors, 1].max
X_OFFSET = -0.1630677793 # -0.2349932
Y_OFFSET = 1.0261700759 # 0.8281560

# Mandelbrot set viewer
class Mandelbrot < Gosu::Window
  def initialize
    super((1920.0 / SCALE).round, (1080.0 / SCALE).round, fullscreen: true)
    @max = 100
    @size = 8
  end

  def needs_cursor? = false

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
    @current_result = parallel_iterations(width,
                                          height,
                                          @max,
                                          @size,
                                          X_OFFSET,
                                          Y_OFFSET,
                                          THREAD_COUNT)
  end

  inline do |builder|
    builder.include '<pthread.h>'
    builder.include '<ruby/thread.h>'
    builder.include '<stdlib.h>'
    builder.include '<string.h>'
    builder.add_link_flags '-pthread'
    builder.prefix File.read(File.join(__dir__, 'prefix.c'))
    builder.c_raw File.read(File.join(__dir__, 'parallel_iterations.c')), arity: 7
  end
end

Mandelbrot.new.show
