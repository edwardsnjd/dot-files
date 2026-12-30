" Name:
"  llm-complete.vim - Minimal completion plugin
"
" Description:
"  - Produces a suggested completion from the current cursor by sending bounded
"  buffer context to an asynchronous external command.
"  - Displays suggestion as virtual text.
"
" Dependencies:
" - Vim 9.0.0067+ with +job, +channel, timers, and +textprop.
" - A completion command configured as an argv List in g:llm_complete_command
"   (default: ['llm-completions']).

if exists('g:loaded_llm_complete')
  finish
endif
let g:loaded_llm_complete = 1

" ----------------------
" External configuration
" ----------------------

let g:llm_complete_command = get(g:, 'llm_complete_command', ['llm-completions'])
let g:llm_complete_timeout_ms = get(g:, 'llm_complete_timeout_ms', 30000)

" -------------------
" AI completion state
" -------------------

let s:active_request = {}
let s:prop_type_name = 'llm_complete_ghost_text'
if empty(prop_type_get(s:prop_type_name))
  call prop_type_add(s:prop_type_name, {
        \ 'highlight': 'Comment',
        \ 'priority': 100,
        \ })
endif

function! s:CurrentContext()
  return {
        \ 'line': line('.'),
        \ 'col': col('.'),
        \ 'changedtick': b:changedtick,
        \ 'mode': mode(1),
        \ }
endfunction

function! s:IsStale(context)
  return empty(a:context)
        \ || line('.') != a:context.line
        \ || col('.') != a:context.col
        \ || b:changedtick != a:context.changedtick
        \ || mode(1) !=# a:context.mode
endfunction

function! s:FinalizeRequest(request, display_output)
  if s:active_request isnot a:request
    return
  endif

  let s:active_request = {}
  call timer_stop(a:request.timeout_timer)
  let suggestion = ''
  try
    if has_key(a:request, 'job')
      call job_stop(a:request.job, 'kill')
    endif
    if a:display_output && !s:IsStale(a:request.context)
      let suggestion = join(readfile(a:request.output_file, 'b'), "\n")
      let suggestion = substitute(suggestion, '\v[\n\t ]*$', '', '')
    endif
  finally
    call delete(a:request.input_file)
    call delete(a:request.output_file)
    if has_key(a:request, 'job')
      unlet a:request.job
    endif
  endtry

  call s:DisplaySuggestion(suggestion, a:request.context)
endfunction

function! s:CancelRequest(request)
  call s:FinalizeRequest(a:request, 0)
endfunction

function! s:Dismiss()
  if !empty(s:active_request)
    call s:CancelRequest(s:active_request)
  endif
  call s:ClearSuggestion()
endfunction

" -------------------------
" Enable/disable per buffer
" -------------------------

function! s:EnableCurrentBuffer()
  let b:llm_complete_enabled = 1
endfunction

function! s:DisableCurrentBuffer()
  let b:llm_complete_enabled = 0
  call s:Dismiss()
endfunction

function! s:ToggleCurrentBuffer()
  if get(b:, 'llm_complete_enabled', 0)
    call s:DisableCurrentBuffer()
  else
    call s:EnableCurrentBuffer()
  endif
endfunction

function! s:InvalidateStaleContext()
  let context = get(s:active_request, 'context', get(b:, 'llm_complete_suggestion', {}))
  if s:IsStale(context)
    call s:Dismiss()
  endif
endfunction

" ---------------------
" Ghost text management
" ---------------------

function! s:DisplayInlineGhostText(suggestion)
  let lines = split(a:suggestion.text, "\n", 1)

  " Empty virtual text renders as garbage
  if !empty(lines[0])
    call prop_add(a:suggestion.line, a:suggestion.col, {
          \ 'type': s:prop_type_name,
          \ 'text': lines[0],
          \ })
  endif

  for line in lines[1:]
    call prop_add(a:suggestion.line, 0, {
          \ 'type': s:prop_type_name,
          \ 'text': line ==# '' ? ' ' : line,
          \ 'text_align': 'below',
          \ })
  endfor
endfunction

function! s:DisplaySuggestion(text, context)
  if empty(a:text) || s:IsStale(a:context)
    return
  endif

  let b:llm_complete_suggestion = extend({'text': a:text}, copy(a:context))
  call s:DisplayInlineGhostText(b:llm_complete_suggestion)
endfunction

function! s:ClearSuggestion()
  if exists('b:llm_complete_suggestion')
    call prop_remove({
          \ 'type': s:prop_type_name,
          \ 'all': 1,
          \ })
    unlet b:llm_complete_suggestion
  endif
endfunction

" --------------------------
" Asynchronous job lifecycle
" --------------------------

function! s:NextSuggestion()
  call s:Dismiss()

  if !get(b:, 'llm_complete_enabled', 0)
    return
  endif

  if type(g:llm_complete_command) != v:t_list || empty(g:llm_complete_command)
    return
  endif

  let request = {
        \ 'context': s:CurrentContext(),
        \ 'input_file': tempname() . '.llm-complete-input',
        \ 'output_file': tempname() . '.llm-complete-output',
        \ 'timeout_timer': -1,
        \ }
  let s:active_request = request
  try
    call writefile(s:GetBufferContext(request.context), request.input_file, 'b')
    let request.timeout_timer = timer_start(
          \ g:llm_complete_timeout_ms,
          \ function('s:RequestTimedOut', [request]))
    let request.job = job_start(g:llm_complete_command, {
          \ 'in_io': 'file',
          \ 'in_name': request.input_file,
          \ 'out_io': 'file',
          \ 'out_name': request.output_file,
          \ 'err_io': 'null',
          \ 'exit_cb': function('s:JobExited', [request]),
          \ })
    if job_status(request.job) ==# 'fail'
      call s:CancelRequest(request)
    endif
  catch
    call s:CancelRequest(request)
  endtry
endfunction

function! s:JobExited(request, _job, status)
  call s:FinalizeRequest(a:request, a:status == 0)
endfunction

function! s:RequestTimedOut(request, _timer)
  call s:CancelRequest(a:request)
endfunction

function! s:GetBufferContext(context)
  let start_line = max([1, a:context.line - 100])
  let lines = getline(start_line, a:context.line + 100)
  let cursor_offset = a:context.line - start_line
  let current_line = lines[cursor_offset]
  let byte_col = a:context.col - 1
  let lines[cursor_offset] = strpart(current_line, 0, byte_col)
        \ . '<@CURSOR@>' . strpart(current_line, byte_col)
  return lines + ['']
endfunction

" ---------------------
" Suggestion acceptance
" ---------------------

function! AcceptSuggestionOrTab()
  if s:IsStale(get(b:, 'llm_complete_suggestion', {}))
    call s:ClearSuggestion()
    return "\<Tab>"
  endif
  return "\<Cmd>AICompleteAccept\<CR>"
endfunction

function! s:AcceptSuggestionMatching(pattern)
  if s:IsStale(get(b:, 'llm_complete_suggestion', {}))
    call s:ClearSuggestion()
    return
  endif

  let suggestion = b:llm_complete_suggestion.text
  call s:ClearSuggestion()

  let accepted = matchstr(suggestion, a:pattern)
  call s:InsertAtCursor(accepted)

  let remainder = suggestion[len(accepted):]
  if empty(remainder)
    call s:NextSuggestion()
  else
    call s:DisplaySuggestion(remainder, s:CurrentContext())
  endif
endfunction

function! s:InsertAtCursor(text)
  let current_line = getline('.')
  let before_cursor = strpart(current_line, 0, col('.') - 1)
  let after_cursor = strpart(current_line, col('.') - 1)

  let new_lines = split(a:text, "\n", 1)
  let new_lines[0] = before_cursor . new_lines[0]
  let cursor_col = len(new_lines[-1]) + 1
  let new_lines[-1] .= after_cursor

  call setline('.', new_lines[0])
  call append('.', new_lines[1:])
  call cursor(line('.') + len(new_lines) - 1, cursor_col)
endfunction

" ------------------
" External interface
" ------------------

augroup LlmComplete
  autocmd!
  autocmd TextChanged,TextChangedI,TextChangedP,CursorMoved,CursorMovedI,ModeChanged * call s:InvalidateStaleContext()
  autocmd BufLeave,WinLeave * call s:Dismiss()
augroup END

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
command! AICompleteDismiss call s:Dismiss()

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
