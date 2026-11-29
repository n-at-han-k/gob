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
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      var b = ([]byte)(line)
    GO
  end

  def test_byte_slice_cast_of_call
    go = transpile('b = Array[byte].(strconv.Itoa(pid))')
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      var b = ([]byte)(strconv.Itoa(pid))
    GO
  end

  def test_byte_slice_cast_as_argument
    go = transpile('_, werr = self.conn.Write(Array[byte].(payload))')
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      _, werr := self.conn.Write(([]byte)(payload))
    GO
  end

  def test_byte_slice_cast_nested_in_call
    go = transpile('err = json.Unmarshal(Array[byte].(raw), @cred)')
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      var err = json.Unmarshal(([]byte)(raw), &cred)
    GO
  end

  # (map[string]int)(x) / (chan int)(x)

  def test_map_cast
    go = transpile('m = Hash[string, int].(counts)')
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      var m = (map[string]int)(counts)
    GO
  end

  def test_chan_cast
    go = transpile('c = Chan[int].(ch)')
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      var c = (chan int)(ch)
    GO
  end

  # string(x) / int64(x) -- named types convert with a plain call

  def test_string_conversion
    go = transpile('s = string(b)')
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      var s = string(b)
    GO
  end

  def test_int64_conversion
    go = transpile('total = int64(n)')
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      var total = int64(n)
    GO
  end

  def test_qualified_type_conversion
    go = transpile('sep = string(os.PathSeparator)')
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      var sep = string(os.PathSeparator)
    GO
  end

  def test_conversion_of_self
    go = transpile('p = string(self)')
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      var p = string(self)
    GO
  end

  # x.(Type) -- assertion

  def test_assertion_to_named_type
    go = transpile('cmd, _ = req["cmd"].(string)')
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      cmd, _ := req["cmd"].(string)
    GO
  end

  def test_assertion_to_map_type
    go = transpile('args, _ = req["args"].(Hash[string, any])')
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      args, _ := req["args"].(map[string]any)
    GO
  end

  def test_assertion_discarding_ok
    go = transpile('status, _ = args["status"].(string)')
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      status, _ := args["status"].(string)
    GO
  end

  # Both forms in one expression: cast wrapping a conversion.

  def test_cast_wrapping_conversion
    go = transpile('b = Array[byte].(fmt.Sprintf("%s:%s\n", msg, string(payload)))')
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      var b = ([]byte)(fmt.Sprintf("%s:%s\n", msg, string(payload)))
    GO
  end
end
