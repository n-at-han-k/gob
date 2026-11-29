# frozen_string_literal: true

require_relative "support/syntax_test"

class ProcTypeTest < SyntaxTest

  def test_proc_no_params_single_return
    go = transpile(<<~GOB)
      module Main
        var :f, Proc[[bool]]
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      var f func() bool
    GO
  end

  def test_proc_one_param_single_return
    go = transpile(<<~GOB)
      module Main
        var :f, Proc[int, [bool]]
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      var f func(int) bool
    GO
  end

  def test_proc_two_params_single_return
    go = transpile(<<~GOB)
      module Main
        var :f, Proc[int, string, [bool]]
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      var f func(int, string) bool
    GO
  end

  def test_proc_multiple_returns
    go = transpile(<<~GOB)
      module Main
        var :f, Proc[int, [bool, error]]
      end
    GOB
    assert_equal(<<~'GO', go)
      package main

      import (
      )

      var f func(int) (bool, error)
    GO
  end
end
