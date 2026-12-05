# Fixes to Prism's Ripper emulation, loaded after it.
#
# Real Ripper interleaves two kinds of event: scanner events as the lexer
# consumes tokens, and parser events as the grammar reduces. A closing token
# is therefore always scanned *before* the production enclosing it is reduced.
#
# Prism's translation walks a finished tree instead, and its
# `with_string_bounds` emits the closing scanner event after the block that
# has already emitted the enclosing parser event. For a string it gives
#
#   tstring_beg, tstring_content, string_literal, tstring_end
#
# where Ripper gives
#
#   tstring_beg, tstring_content, tstring_end, string_literal
#
# A consumer that only collects events never notices. syntax_tree does more:
# it keeps its own token list from the scanner events and, in
# on_string_literal, calls consume_tstring_end, which searches that list for a
# TStringEnd. Under the order above the token has not arrived yet, so every
# string literal fails with "Cannot find expected string ending".
#
# The wrapper below takes the reduction as a separate lambda so the closing
# token is scanned between the content and the reduction, as Ripper does.
module Prism
  module Translation
    class Ripper
      private

      # Mirrors upstream's with_string_bounds, except `finish` runs after the
      # closing scanner event rather than before it.
        def with_string_bounds_ordered(node, finish)
          assoc = !(opening = node.opening)&.include?(":") && node.closing&.end_with?(":")
          is_heredoc = opening&.start_with?("<<")

          if is_heredoc
            bounds(node.opening_loc)
            on_heredoc_beg(node.opening)
          elsif opening&.start_with?(":", "%s")
            bounds(node.opening_loc)
            on_symbeg(node.opening)
          elsif opening&.start_with?("`", "%x")
            bounds(node.opening_loc)
            on_backtick(node.opening)
          elsif opening && !opening.start_with?("?")
            bounds(node.opening_loc)
            on_tstring_beg(opening)
          end

          parts = yield

          if assoc
            if node.closing != ":"
              bounds(node.closing_loc)
              on_label_end(node.closing)
            end
            return finish.call(parts)
          end

          if is_heredoc
            bounds(node.closing_loc)
            on_heredoc_end(node.closing)
          elsif node.closing_loc
            bounds(node.closing_loc)
            on_tstring_end(node.closing)
          end

          finish.call(parts)
        end

      public

      def visit_string_node(node)
        opening = node.opening
        content = node.content

        # A ?x character literal carries no opening or closing token.
        if opening == "?"
          bounds(node.location)
          return on_CHAR("?#{content}")
        end

        if opening&.start_with?("<<~")
          finish = lambda do |heredoc|
            bounds(node.location)
            on_string_literal(heredoc)
          end
          return with_string_bounds_ordered(node, finish) do
            visit_heredoc_string_node(node.to_interpolated)
          end
        end

        if content.empty?
          finish = lambda do |_parts|
            bounds(node.location)
            on_string_literal(on_string_content)
          end
          return with_string_bounds_ordered(node, finish) { nil }
        end

        finish = lambda do |tstring_content|
          bounds(node.location)
          on_string_literal(on_string_add(on_string_content, tstring_content))
        end
        with_string_bounds_ordered(node, finish) do
          bounds(node.content_loc)
          on_tstring_content(content)
        end
      end

      # "a #{b}" -- same inversion, same fix.
      def visit_interpolated_string_node(node)
        if node.opening&.start_with?("<<~")
          finish = lambda do |heredoc|
            bounds(node.location)
            on_string_literal(heredoc)
          end
          return with_string_bounds_ordered(node, finish) do
            visit_heredoc_string_node(node)
          end
        end

        # Adjacent literals ("a" "b") reduce per part, and each part carries
        # its own opening and closing, so the parts order themselves.
        if !node.heredoc? && node.parts.length > 1 &&
           node.parts.any? { |part|
             (part.is_a?(StringNode) || part.is_a?(InterpolatedStringNode)) &&
               !part.opening_loc.nil?
           }
          finish = lambda { |content| content }
          return with_string_bounds_ordered(node, finish) do
            first, *rest = node.parts
            rest.inject(visit(first)) do |content, part|
              concat = visit(part)
              bounds(part.location)
              on_string_concat(content, concat)
            end
          end
        end

        finish = lambda do |parts|
          bounds(node.location)
          on_string_literal(parts)
        end
        with_string_bounds_ordered(node, finish) do
          bounds(node.parts.first.location)
          node.parts.inject(on_string_content) do |content, part|
            on_string_add(content, visit_string_content(part))
          end
        end
      end

      # :"a #{b}"
      def visit_interpolated_symbol_node(node)
        finish = lambda do |parts|
          bounds(node.location)
          on_dyna_symbol(parts)
        end
        with_string_bounds_ordered(node, finish) do
          bounds(node.parts.first.location)
          node.parts.inject(on_string_content) do |content, part|
            on_string_add(content, visit_string_content(part))
          end
        end
      end

      # `echo #{x}`
      def visit_interpolated_x_string_node(node)
        if node.opening.start_with?("<<~")
          finish = lambda do |heredoc|
            bounds(node.location)
            on_xstring_literal(heredoc)
          end
          return with_string_bounds_ordered(node, finish) do
            visit_heredoc_x_string_node(node)
          end
        end

        finish = lambda do |parts|
          bounds(node.location)
          on_xstring_literal(parts)
        end
        with_string_bounds_ordered(node, finish) do
          bounds(node.parts.first.location)
          node.parts.inject(on_xstring_new) do |content, part|
            on_xstring_add(content, visit_string_content(part))
          end
        end
      end

      # `echo hi`
      def visit_x_string_node(node)
        if node.unescaped.empty?
          finish = lambda do |_|
            bounds(node.location)
            on_xstring_literal(on_xstring_new)
          end
          return with_string_bounds_ordered(node, finish) { nil }
        end

        if node.opening.start_with?("<<~")
          finish = lambda do |heredoc|
            bounds(node.location)
            on_xstring_literal(heredoc)
          end
          return with_string_bounds_ordered(node, finish) do
            visit_heredoc_x_string_node(node.to_interpolated)
          end
        end

        finish = lambda do |content|
          bounds(node.location)
          on_xstring_literal(on_xstring_add(on_xstring_new, content))
        end
        with_string_bounds_ordered(node, finish) do
          bounds(node.content_loc)
          on_tstring_content(node.content)
        end
      end

      # :foo, :"foo", "foo": -- only the quoted forms carry a closing token
      # that has to be scanned before the reduction.
      def visit_symbol_node(node)
        opening = node.opening

        if opening&.match?(/^%s|['"]:?$/)
          finish = lambda do |content|
            bounds(node.location)
            on_dyna_symbol(content)
          end
          return with_string_bounds_ordered(node, finish) do
            bounds(node.content_loc)
            content = on_string_content
            value = node.content
            unless value.empty?
              content = on_string_add(content, on_tstring_content(value))
            end
            content
          end
        end

        finish = lambda { |result| result }
        with_string_bounds_ordered(node, finish) do
          if node.closing == ":"
            bounds(node.location)
            on_label("#{node.content}:")
          elsif opening.nil? && node.closing_loc.nil?
            bounds(node.content_loc)
            on_symbol_literal(visit_token(node.content))
          else
            bounds(node.content_loc)
            on_symbol_literal(on_symbol(visit_token(node.content)))
          end
        end
      end
    end
  end
end

# ---------------------------------------------------------------------------
# The same inversion, for the `end` keyword.
#
# visit_begin_node and visit_def_node visit their clauses first and only then
# scan `end`. syntax_tree's on_ensure reaches for it while reducing the ensure
# clause -- `ending = find_keyword(:end)` -- and gets nil, then dies on
# `ending.location`. Real Ripper has lexed `end` by then.
#
# find_keyword only searches, it does not consume, so scanning `end` before
# the clauses is enough; each clause event sets its own bounds, so positions
# are unaffected.
module Prism
  module Translation
    class Ripper
      def visit_begin_node(node)
        if node.begin_keyword_loc
          bounds(node.begin_keyword_loc)
          on_kw("begin")
        end

        if node.end_keyword_loc
          bounds(node.end_keyword_loc)
          on_kw("end")
        end

        clauses = visit_begin_node_clauses(node.begin_keyword_loc, node, false)

        bounds(node.location)
        on_begin(clauses)
      end
    end
  end
end

# ---------------------------------------------------------------------------
# Ripper.lex, for syntax_tree's lambda_locals.
#
# syntax_tree calls Ripper.lex(source) in one place: to recover the
# block-local variables of `->(x; a, b) {}`, which Ripper itself did not
# report before 3.2. Prism's own Ripper.lex routes through Prism.lex_compat,
# which wants lex_compat.rb and StringScanner -- neither of which is here.
#
# Its state machine only ever looks at on_semicolon, on_ident, on_comma and
# on_rparen, and bails to [] on anything unexpected, so a scanner that
# recognises those four and labels everything else is enough. Being wrong in
# the conservative direction costs nothing: it yields no block-locals, which
# is the right answer for every lambda that declares none.
module Prism
  module Translation
    class Ripper
      IDENT_START = /[A-Za-z_]/
      IDENT_CHAR = /[A-Za-z0-9_]/

      def self.lex(source, _lineno = 1, **)
        tokens = []
        line = 1
        col = 0
        i = 0
        len = source.length

        while i < len
          ch = source[i]

          type, value =
            case ch
            when ";"  then [:on_semicolon, ";"]
            when ","  then [:on_comma, ","]
            when ")"  then [:on_rparen, ")"]
            when "("  then [:on_lparen, "("]
            when "\n" then [:on_nl, "\n"]
            when " ", "\t" then [:on_sp, ch]
            else
              if ch =~ IDENT_START
                j = i
                j += 1 while j < len && source[j] =~ IDENT_CHAR
                word = source[i...j]
                [:on_ident, word]
              else
                [:on_other, ch]
              end
            end

          tokens << [[line, col], type, value]

          if value == "\n"
            line += 1
            col = 0
          else
            col += value.length
          end
          i += value.length
        end

        tokens
      end
    end
  end
end

# visit_def_node, same reorder: `end` is scanned before the body, so an
# `ensure` clause inside the body can find it.
module Prism
  module Translation
    class Ripper
      def visit_def_node(node)
        bounds(node.def_keyword_loc)
        on_kw("def")

        receiver = visit(node.receiver)
        operator =
          if !node.operator_loc.nil?
            bounds(node.operator_loc)
            node.operator == "." ? on_period(".") : on_op("::")
          end

        bounds(node.name_loc)
        name = visit_token(node.name_loc.slice)

        if node.lparen_loc
          bounds(node.lparen_loc)
          on_lparen("(")
        end

        parameters =
          if node.parameters.nil?
            bounds(node.location)
            on_params(nil, nil, nil, nil, nil, nil, nil)
          else
            visit(node.parameters)
          end

        if !node.lparen_loc.nil?
          bounds(node.rparen_loc)
          on_rparen(")")
          bounds(node.lparen_loc)
          parameters = on_paren(parameters)
        end

        if node.equal_loc
          bounds(node.equal_loc)
          on_op("=")
        end

        # Moved ahead of the body.
        if node.end_keyword_loc
          bounds(node.end_keyword_loc)
          on_kw("end")
        end

        bodystmt =
          if node.equal_loc.nil?
            visit_body_node(node.rparen_loc || node.end_keyword_loc, node.body)
          else
            body = visit(node.body.body.first)

            bounds(node.body.location)
            on_bodystmt(body, nil, nil, nil)
          end

        bounds(node.location)
        if receiver
          on_defs(receiver, operator, name, parameters, bodystmt)
        else
          on_def(name, parameters, bodystmt)
        end
      end
    end
  end
end
