" Vim syntax file for the Roc programming language (roc-lang.org)
" Simple, based on the tree-sitter-rock grammar. < 100 lines.

if exists("b:current_syntax")
  finish
endif

let s:cpo_save = &cpo
set cpo&vim

" Comments -------------------------------------------------------------
syn region  rocComment      start="//"  end="$"    contains=rocTodo,rocCommentBlock,@Spell
syn region  rocCommentBlock start="/\*" end="\*/"  contains=rocCommentBlock,rocTodo,@Spell
syn keyword rocTodo        contained TODO FIXME XXX HACK NOTE

" Literals -------------------------------------------------------------
syn match   rocNumber       "\d\+"
syn match   rocFloat        "\d\+\.\d\+"
syn region  rocString       start=+"+ skip=+\\"+ end=+"+   contains=rocEscape
syn region  rocChar         start=+'+ skip=+\\'+ end=+'+  contains=rocEscape
syn match   rocEscape       "\\." contained
syn keyword rocBoolean      true false
syn match   rocHole         "_"

" Names ----------------------------------------------------------------
syn match   rocIdentifier   "[a-z_][a-zA-Z0-9_]*"
syn match   rocType         "[A-Z][a-zA-Z0-9_]*"
syn match   rocModulePath   display "[a-zA-Z_][a-zA-Z0-9_]*::[a-zA-Z_][a-zA-Z0-9_]*"
syn match   rocReceiver     contained "[~^]*@"
" Division uses `//` (comments), so `/` is intentionally excluded.
syn match   rocOperator     "[+\-*%=!<>$|&;^~]\+"

" Keywords -------------------------------------------------------------
syn keyword rocKeyword      lang mod extern unsafe infix type struct enum trait impl
syn keyword rocConditional  if then else match for in while loop
syn keyword rocStatement    return break continue
syn keyword rocKeyword      where as

" Arrows / patterns ----------------------------------------------------
syn match   rocArrow        "->\|!->\|\~>"
syn match   rocArrow        "=>"
syn match   rocArrow        "\.\."

" Default grouping -----------------------------------------------------
hi def link rocComment        Comment
hi def link rocCommentBlock   Comment
hi def link rocTodo           Todo
hi def link rocNumber         Number
hi def link rocFloat          Float
hi def link rocString         String
hi def link rocChar           Character
hi def link rocEscape         SpecialChar
hi def link rocBoolean        Boolean
hi def link rocHole           Special
hi def link rocIdentifier     Normal
hi def link rocType           Type
hi def link rocModulePath     Define
hi def link rocReceiver       PreProc
hi def link rocOperator       Operator
hi def link rocKeyword        Keyword
hi def link rocConditional    Conditional
hi def link rocStatement      Statement
hi def link rocArrow          Statement

let b:current_syntax = "roc"

let &cpo = s:cpo_save
unlet s:cpo_save