# a comment
=begin
an embedded document
=end
class Foo < Bar
  attr_accessor :name
  def initialize(name = "x #{y}", *rest, &blk)
    @name = name; @@count ||= 0; $g = %w(a b c)
    s = 'single \'q\''; r = /ab+c/i; q = %q{curly {nested}}
    return nil unless name =~ /^\d+$/ && 1.5e3 <=> 2
  end
end
puts <<-EOS
  here doc
  EOS
__END__
ignored
