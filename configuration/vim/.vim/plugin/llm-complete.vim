" Name:
"  llm-complete.vim - Minimal completion plugin
"
" Description:
"  - Produces a suggested completion from the current cursor
"  position by sending it through an external command.
"  - Displays suggestion as virtual text.
"
" Dependencies:
" - Vim 8.0+ with +textprop feature.
" - Shell command for a completion (default: llm-completions).

if exists('g:loaded_llm_complete')
  finish
endif
let g:loaded_llm_complete = 1

" ----------------------
" External configuration
" ----------------------

let g:llm_complete_script = get(g:, 'llm_complete_script', 'llm-completions')
let g:llm_complete_model = get(g:, 'llm_complete_model', 'codellama:7b-code')

" -------------------------
" Enable/disable per buffer
" -------------------------

function! s:EnableCurrentBuffer()
  let b:llm_complete_enabled = 1

  augroup VimAIComplete
    autocmd! * <buffer>
    autocmd InsertLeave <buffer> call s:ClearSuggestion()
    autocmd TextChangedI <buffer> call s:ClearSuggestionIfTextChanged()
  augroup END

  call s:EnsureGhostTextProperty()
endfunction

function! s:DisableCurrentBuffer()
  augroup VimAIComplete
    autocmd! * <buffer>
  augroup END
  call s:ClearSuggestion()
  let b:llm_complete_enabled = 0
endfunction

function! s:ToggleCurrentBuffer()
  if get(b:, 'llm_complete_enabled', 0)
    call s:DisableCurrentBuffer()
  else
    call s:EnableCurrentBuffer()
  endif
endfunction

" ---------------------
" Ghost text management
" ---------------------

let s:prop_type_defined = 0
let s:prop_type_name = 'llm_complete_ghost_text'

function! s:EnsureGhostTextProperty()
  if s:prop_type_defined
    return
  endif

  if !has('textprop')
    echohl WarningMsg
    echo "vim-ai-complete requires +textprop feature"
    echohl None
    return
  endif

  try
    call prop_type_add(s:prop_type_name, {
          \ 'highlight': 'Comment',
          \ 'priority': 100,
          \ })
  catch /E969/
    " Property type already exists
  endtry

  let s:prop_type_defined = 1
endfunction

function! s:DisplayInlineGhostText(suggestion)
  " Empty virtual text renders as garbage
  if !empty(a:suggestion.lines[0])
    call prop_add(a:suggestion.line, a:suggestion.col, {
          \ 'type': s:prop_type_name,
          \ 'bufnr': a:suggestion.bufnr,
          \ 'text': a:suggestion.lines[0],
          \ })
  endif

  for i in range(1, len(a:suggestion.lines) - 1)
    call prop_add(a:suggestion.line, 0, {
          \ 'type': s:prop_type_name,
          \ 'bufnr': a:suggestion.bufnr,
          \ 'text': a:suggestion.lines[i],
          \ 'text_align': 'below',
          \ })
  endfor
endfunction

function! s:RemoveGhostText(suggestion)
  call prop_remove({
        \ 'type': s:prop_type_name,
        \ 'bufnr': a:suggestion.bufnr,
        \ 'all': 1,
        \ })
endfunction

" -------------------
" AI completion state
" -------------------

function! s:NextSuggestion()
  call s:ClearSuggestion()
  call s:QueueNextSuggestion()
endfunction

function! s:DisplaySuggestion(suggestion)
  if empty(a:suggestion)
    return
  endif

  let suggestion_lines = split(a:suggestion, "\n", 1)

  let b:llm_complete_suggestion = {
        \ 'lines': suggestion_lines,
        \ 'bufnr': bufnr('%'),
        \ 'line':  line('.'),
        \ 'col':   col('.'),
        \ }

  call s:DisplayInlineGhostText(b:llm_complete_suggestion)
  let b:llm_complete_suggestion.changedtick = b:changedtick
endfunction

function! s:ClearSuggestionIfTextChanged()
  if exists('b:llm_complete_suggestion')
        \ && b:llm_complete_suggestion.changedtick != b:changedtick
    call s:ClearSuggestion()
  endif
endfunction

function! s:ClearSuggestion()
  if exists('b:llm_complete_suggestion')
    try
      call s:RemoveGhostText(b:llm_complete_suggestion)
    catch
      " Silently fail
    endtry

    unlet b:llm_complete_suggestion
  endif
endfunction

" Accept current suggestion or type tab
function! AcceptSuggestionOrTab()
  if !exists('b:llm_complete_suggestion')
    return "\<Tab>"
  endif

  let suggestion = b:llm_complete_suggestion
  call s:ClearSuggestion()

  " Insert verbatim via register; typeahead/paste mode mangles whitespace
  call setreg('z', join(suggestion.lines, "\n"))
  return "\<C-r>\<C-o>z"
endfunction

" Accept the start of the suggestion matching pattern; keep the rest as ghost text
function! s:AcceptSuggestionMatching(pattern)
  if !exists('b:llm_complete_suggestion')
    return
  endif

  let suggestion = join(b:llm_complete_suggestion.lines, "\n")
  call s:ClearSuggestion()

  let accepted = matchstr(suggestion, a:pattern)
  call s:InsertAtCursor(accepted)

  let remainder = suggestion[len(accepted):]
  if empty(remainder)
    call s:QueueNextSuggestion()
  else
    call s:DisplaySuggestion(remainder)
  endif
endfunction

function! s:InsertAtCursor(text)
  let line = getline('.')
  let before_cursor = strpart(line, 0, col('.') - 1)
  let after_cursor = strpart(line, col('.') - 1)

  let new_lines = split(a:text, "\n", 1)
  let new_lines[0] = before_cursor . new_lines[0]
  let cursor_col = len(new_lines[-1]) + 1
  let new_lines[-1] .= after_cursor

  call setline('.', new_lines[0])
  call append('.', new_lines[1:])
  call cursor(line('.') + len(new_lines) - 1, cursor_col)
endfunction

function! s:QueueNextSuggestion()
  call timer_start(5, function('s:RequestSuggestion'))
endfunction

function! s:RequestSuggestion(_timer)
  if !get(b:, 'llm_complete_enabled', 0)
    return
  endif

  let suggestion = s:ExecuteCompletionRequest()
  if !empty(suggestion)
    call s:DisplaySuggestion(suggestion)
  endif
endfunction

function! s:ExecuteCompletionRequest()
  " Write context to temporary file
  let context = s:GetBufferContextAroundCursor()
  let tmpfile = tempname()
  call writefile(split(context, "\n"), tmpfile)

  " Call external script with context file as stdin
  " Redirect stderr to null to avoid ollama interactive ANSI
  let cmd = printf('%s < %s 2>/dev/null', g:llm_complete_script, tmpfile)
  let suggestion = system(cmd)

  " Clean up
  call delete(tmpfile)

  " Remove trailing whitespace
  return substitute(suggestion, '\v[\n\t ]*$', '', '')
endfunction

function! s:GetBufferContextAroundCursor()
  let line = line('.')
  let col = col('.') - 1

  let start_line = max([1, line - 100])
  let end_line = min([line('$'), line + 100])
  let lines = getline(start_line, end_line)

  " Insert cursor marker at current position
  let cursor_offset = line - start_line
  let current_line = lines[cursor_offset]
  let lines[cursor_offset] = strpart(current_line, 0, col) . '<@CURSOR@>' . strpart(current_line, col)

  return join(lines, "\n")
endfunction

" ------------------
" External interface
" ------------------

" Commands:
command! AICompleteEnable call s:EnableCurrentBuffer()
command! AICompleteDisable call s:DisableCurrentBuffer()
command! AICompleteToggle call s:ToggleCurrentBuffer()
command! AICompleteSuggest call s:NextSuggestion()
" Everything: any character including newline (\_.), as many as possible
command! AICompleteAccept call s:AcceptSuggestionMatching('\v\_.*')
" Line: all characters up to the first newline, plus the newline if present (\n?)
command! AICompleteAcceptLine call s:AcceptSuggestionMatching('\v^[^\n]*\n?')
" Word: leading whitespace including newlines (\_s*), one or more word
" characters, then trailing spaces or tabs on the same line.
" Not \S: in Vim it also matches newline, so a word would run onto the next line.
command! AICompleteAcceptWord call s:AcceptSuggestionMatching('\v^\_s*[^ \t\n]+[ \t]*')
command! AICompleteDismiss call s:ClearSuggestion()

" Mappings:
inoremap <Plug>(AICompleteSuggest) <Cmd>AICompleteSuggest<CR>
inoremap <Plug>(AICompleteAccept)  <Cmd>AICompleteAccept<CR>
inoremap <Plug>(AICompleteAcceptLine) <Cmd>AICompleteAcceptLine<CR>
inoremap <Plug>(AICompleteAcceptWord) <Cmd>AICompleteAcceptWord<CR>
inoremap <Plug>(AICompleteDismiss) <Cmd>AICompleteDismiss<CR>

" Suggested key mappings:
"inoremap <C-x><C-u> <Plug>(AICompleteSuggest)
"inoremap <C-l>      <Plug>(AICompleteSuggest)
"inoremap <C-y>      <Plug>(AICompleteAccept)
"inoremap <C-b>      <Plug>(AICompleteAcceptWord)
"inoremap <C-n>      <Plug>(AICompleteAcceptLine)
"inoremap <C-e>      <Plug>(AICompleteDismiss)
