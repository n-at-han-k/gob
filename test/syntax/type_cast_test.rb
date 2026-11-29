# frozen_string_literal: true

require_relative "support/syntax_test"

# Type.(x) converts; x.(Type) asserts.
#
# The Type.(x) form exists for type syntax that is not a callable Ruby
# receiver -- Array[byte], Hash[string, int], @@T. A named type converts
# with a plain call: string(b), int64(n).
class TypeCastTest < SyntaxTest

  # ([]byte)(x)

  def test_byte_slice_cast_of_local
    go = transpile('b = Array[byte].(line)')
    assert_includes(go, "([]byte)(line)")
  end

  def test_byte_slice_cast_of_call
    go = transpile('b = Array[byte].(strconv.Itoa(pid))')
    assert_includes(go, "([]byte)(strconv.Itoa(pid))")
  end

  def test_byte_slice_cast_as_argument
    go = transpile('_, werr = self.conn.Write(Array[byte].(payload))')
    assert_includes(go, "self.conn.Write(([]byte)(payload))")
  end

  def test_byte_slice_cast_nested_in_call
    go = transpile('err = json.Unmarshal(Array[byte].(raw), @cred)')
    assert_includes(go, "json.Unmarshal(([]byte)(raw), &cred)")
  end

  # (map[string]int)(x) / (chan int)(x)

  def test_map_cast
    go = transpile('m = Hash[string, int].(counts)')
    assert_includes(go, "(map[string]int)(counts)")
  end

  def test_chan_cast
    go = transpile('c = Chan[int].(ch)')
    assert_includes(go, "(chan int)(ch)")
  end

  # string(x) / int64(x) -- named types convert with a plain call

  def test_string_conversion
    go = transpile('s = string(b)')
    assert_includes(go, "string(b)")
  end

  def test_int64_conversion
    go = transpile('total = int64(n)')
    assert_includes(go, "int64(n)")
  end

  def test_qualified_type_conversion
    go = transpile('sep = string(os.PathSeparator)')
    assert_includes(go, "string(os.PathSeparator)")
  end

  def test_conversion_of_self
    go = transpile('p = string(self)')
    assert_includes(go, "string(self)")
  end

  # x.(Type) -- assertion

  def test_assertion_to_named_type
    go = transpile('cmd, _ = req["cmd"].(string)')
    assert_includes(go, 'req["cmd"].(string)')
  end

  def test_assertion_to_map_type
    go = transpile('args, _ = req["args"].(Hash[string, any])')
    assert_includes(go, 'req["args"].(map[string]any)')
  end

  def test_assertion_discarding_ok
    go = transpile('status, _ = args["status"].(string)')
    assert_includes(go, 'status, _ := args["status"].(string)')
  end

  # Both forms in one expression: cast wrapping a conversion.

  def test_cast_wrapping_conversion
    go = transpile('b = Array[byte].(fmt.Sprintf("%s:%s\n", msg, string(payload)))')
    assert_includes(go, '([]byte)(fmt.Sprintf("%s:%s\n", msg, string(payload)))')
  end
end
