" Name:
"  llm-complete.vim - Minimal completion plugin
"
" Description:
"  - Produces a suggested completion from the current cursor
"  position by sending it through an external command.
"  - Displays suggestion as virtual text.
"
" Dependencies:
" - Vim 9.0.0067+ with +textprop feature (virtual text).
" - Shell command for a completion (default: llm-completions).

if exists('g:loaded_llm_complete')
  finish
endif
let g:loaded_llm_complete = 1

" ----------------------
" External configuration
" ----------------------

let g:llm_complete_script = get(g:, 'llm_complete_script', 'llm-completions')

" -------------------------
" Enable/disable per buffer
" -------------------------

function! s:EnableCurrentBuffer()
  let b:llm_complete_enabled = 1

  augroup LlmComplete
    autocmd! * <buffer>
    autocmd InsertLeave <buffer> call s:ClearSuggestion()
    autocmd TextChangedI <buffer> call s:ClearSuggestionIfTextChanged()
  augroup END

  call s:EnsureGhostTextProperty()
endfunction

function! s:DisableCurrentBuffer()
  augroup LlmComplete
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

let s:prop_type_name = 'llm_complete_ghost_text'

function! s:EnsureGhostTextProperty()
  if !has('textprop')
    echohl WarningMsg
    echo "llm-complete requires +textprop feature"
    echohl None
    return
  endif

  if empty(prop_type_get(s:prop_type_name))
    call prop_type_add(s:prop_type_name, {
          \ 'highlight': 'Comment',
          \ 'priority': 100,
          \ })
  endif
endfunction

function! s:DisplayInlineGhostText(suggestion)
  let lines = split(a:suggestion.text, "\n", 1)

  " Empty virtual text renders as garbage
  if !empty(lines[0])
    call prop_add(a:suggestion.line, a:suggestion.col, {
          \ 'type': s:prop_type_name,
          \ 'bufnr': a:suggestion.bufnr,
          \ 'text': lines[0],
          \ })
  endif

  for line in lines[1:]
    call prop_add(a:suggestion.line, 0, {
          \ 'type': s:prop_type_name,
          \ 'bufnr': a:suggestion.bufnr,
          \ 'text': line,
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

function! s:DisplaySuggestion(text)
  if empty(a:text)
    return
  endif

  let b:llm_complete_suggestion = {
        \ 'text':  a:text,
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
  return exists('b:llm_complete_suggestion') ? "\<Cmd>AICompleteAccept\<CR>" : "\<Tab>"
endfunction

" Accept the start of the suggestion matching pattern; keep the rest as ghost text
function! s:AcceptSuggestionMatching(pattern)
  if !exists('b:llm_complete_suggestion')
    return
  endif

  let suggestion = b:llm_complete_suggestion.text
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

  call s:DisplaySuggestion(s:ExecuteCompletionRequest())
endfunction

function! s:ExecuteCompletionRequest()
  " Redirect stderr to null to avoid ollama interactive ANSI
  let cmd = g:llm_complete_script . ' 2>/dev/null'
  let suggestion = system(cmd, s:GetBufferContextAroundCursor())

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

  return join(lines, "\n") . "\n"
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
inoremap <Plug>(AICompleteAccept) <Cmd>AICompleteAccept<CR>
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
