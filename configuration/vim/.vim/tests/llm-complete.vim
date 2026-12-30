set nocompatible
set hidden
highlight Comment ctermfg=Gray
let s:directory = expand('<sfile>:p:h')
execute 'source' fnameescape(s:directory . '/../plugin/llm-complete.vim')
let s:sid = filter(getscriptinfo(), {_, script -> script.name =~# '/plugin/llm-complete.vim$'})[0].sid
let s:temp_directory = fnamemodify(tempname(), ':h')

function! s:Call(name, args)
  return call(function('<SNR>' . s:sid . '_' . a:name), a:args)
endfunction

function! s:State()
  return getscriptinfo({'sid': s:sid})[0].variables.active_request
endfunction

function! s:Suggestion()
  return get(b:, 'llm_complete_suggestion', {})
endfunction

function! s:Request()
  " getscriptinfo() copies dictionaries; the timeout callback holds the live request.
  return get(timer_info(s:State().timeout_timer)[0].callback, 'args')[0]
endfunction

function! s:IsActive(request)
  return !empty(s:State()) && s:Request() is a:request
endfunction

function! s:Wait(predicate)
  let start = reltime()
  while !a:predicate() && reltimefloat(reltime(start)) < 3
    sleep 10m
  endwhile
  call assert_true(a:predicate(), 'Timed out waiting for completion state')
endfunction

function! s:Reset()
  AICompleteDismiss
  enew!
  call setline(1, 'original')
  call cursor(1, 2)
  AICompleteEnable
  let g:llm_complete_timeout_ms = 2000
endfunction

function! s:Start(delay, text, status)
  let g:llm_complete_command = ['python3', s:directory . '/completion-command.py', string(a:delay), a:text, string(a:status)]
  AICompleteSuggest
  return s:Request()
endfunction

function! s:Finished(request)
  call s:Wait({-> !s:IsActive(a:request)})
  call assert_equal([], timer_info(a:request.timeout_timer), 'Request timer must be stopped')
  call assert_false(has_key(a:request, 'job'))
endfunction

function! s:NoSuggestion()
  call assert_equal({}, s:Suggestion())
  call assert_equal([], prop_list(1, {
        \ 'end_lnum': line('$'),
        \ 'types': ['llm_complete_ghost_text'],
        \ }), 'No ghost text may remain')
endfunction

function! s:TestOutput()
  call s:Reset()
  let request = s:Start(0.05, "first\nsecond\n\t ", 0)
  call s:Finished(request)
  call assert_equal("first\nsecond", s:Suggestion().text)
  call s:Reset()
  let request = s:Start(0.0, 'context', 0)
  call s:Finished(request)
  call assert_equal('o<@CURSOR@>riginal', s:Suggestion().text)
  call s:Reset()
  let request = s:Start(0.15, 'stale', 0)
  call s:Wait({-> has_key(request, 'job')})
  call setline(1, 'changed without an insert-mode event')
  call s:Finished(request)
  call s:NoSuggestion()
  for result in [['', 0], ['discard', 1]]
    call s:Reset()
    call s:Finished(s:Start(0.0, result[0], result[1]))
    call s:NoSuggestion()
  endfor
endfunction

function! s:TestBlankGhostLines()
  call s:Reset()
  call s:Show("first\n\nthird")
  let texts = map(prop_list(1, {
        \ 'types': ['llm_complete_ghost_text'],
        \ }), {_, property -> property.text})
  call assert_equal(1, count(texts, ' '))
  call assert_equal(0, count(texts, ''))
endfunction

function! s:TestLifecycle()
  call s:Reset()
  let request = s:Start(0.5, 'late', 0)
  call s:Wait({-> has_key(request, 'job')})
  let input = request.input_file
  call assert_true(filereadable(input))
  call assert_true(s:IsActive(request), 'Vim remains responsive while the command runs')
  AICompleteDismiss
  call assert_false(s:IsActive(request), 'Dismiss must cancel the pending request immediately')
  call s:Finished(request)
  call assert_false(filereadable(input))
  call s:NoSuggestion()

  let immediate = s:Start(0.3, 'immediate', 0)
  let input = immediate.input_file
  AICompleteDismiss
  call s:Finished(immediate)
  call assert_false(filereadable(input))

  let old = s:Start(0.3, 'old', 0)
  call s:Wait({-> has_key(old, 'job')})
  let new = s:Start(0.05, 'new', 0)
  call s:Call('JobExited', [old, v:null, 0])
  call assert_true(s:Request() is new)
  call s:Finished(new)
  call assert_equal('new', s:Suggestion().text)

  call s:Reset()
  let g:llm_complete_timeout_ms = 30
  let request = s:Start(0.5, 'timeout', 0)
  call s:Wait({-> has_key(request, 'input_file')})
  let input = request.input_file
  call s:Finished(request)
  call assert_false(filereadable(input))
  call s:NoSuggestion()

  for command in [[], ['/nonexistent/llm-complete-command'], ['python3', {}]]
    let g:llm_complete_command = command
    AICompleteSuggest
    call s:Wait({-> empty(s:State())})
    call s:NoSuggestion()
  endfor
endfunction

function! s:TestFiles()
  for action in ['success', 'failure', 'cancel', 'timeout', 'missing-files']
    call s:Reset()
    if action ==# 'timeout'
      let g:llm_complete_timeout_ms = 100
    endif
    let request = s:Start(0.3, 'result', action ==# 'failure' ? 1 : 0)
    call s:Wait({-> has_key(request, 'job')})
    let files = [request.input_file, request.output_file]
    call assert_true(filereadable(files[1]))
    if action ==# 'missing-files'
      for path in files
        call delete(path)
      endfor
    endif
    if action ==# 'cancel' || action ==# 'missing-files'
      AICompleteDismiss
    endif
    call s:Finished(request)
    for path in files
      call assert_false(filereadable(path), action . ': leaked ' . path)
    endfor
  endfor
endfunction

function! s:Show(text)
  call s:Call('DisplaySuggestion', [a:text, s:Call('CurrentContext', [])])
endfunction

function! s:TestContext()
  for event in ['TextChanged', 'TextChangedI', 'TextChangedP', 'CursorMoved', 'CursorMovedI']
    call s:Reset()
    let request = s:Start(0.3, 'result', 0)
    execute 'doautocmd' event
    call assert_true(s:IsActive(request), event . ': unchanged context must survive')
    call setline(1, 'edited')
    execute 'doautocmd' event
    call assert_false(s:IsActive(request), event . ': changed context must cancel')
    call s:Show('ghost')
    call cursor(1, 3)
    execute 'doautocmd' event
    call s:NoSuggestion()
  endfor

  call s:Reset()
  let request = s:Start(0.3, 'result', 0)
  execute 'doautocmd ModeChanged i:' . mode(1)
  call assert_true(s:IsActive(request))
  let request.context.mode = 'i'
  execute 'doautocmd ModeChanged i:' . mode(1)
  call assert_false(s:IsActive(request))

  for departure in ['enew!', 'split', 'AICompleteDisable', 'AICompleteDismiss', 'bunload!', 'bwipeout!']
    call s:Reset()
    let request = s:Start(0.3, 'late', 0)
    execute departure
    call assert_false(s:IsActive(request), departure)
    call s:NoSuggestion()
    silent! only!
    call s:Reset()
    let oldbuf = bufnr('%')
    call s:Show('ghost')
    execute departure
    call assert_equal({}, s:Suggestion(), departure)
    if bufloaded(oldbuf)
      call assert_equal([], prop_list(1, {'bufnr': oldbuf}), departure)
    endif
    silent! only!
  endfor

  for departure in ['bunload!', 'bwipeout!']
    call s:Reset()
    let other = bufnr('%')
    enew!
    AICompleteEnable
    let request = s:Start(0.3, 'current', 0)
    execute departure other
    call assert_true(s:IsActive(request), 'Unloading another buffer must not cancel current request')
  endfor
endfunction

function! s:TestUnrelatedUnload()
  call s:Reset()
  let other = bufadd(tempname())
  call bufload(other)
  call s:Show('current')
  execute 'bwipeout!' other
  call assert_equal('current', s:Suggestion().text, 'Unrelated unload must preserve the suggestion')
endfunction

function! s:TestAcceptance()
  call s:Reset()
  call s:Show('first second')
  AICompleteAcceptWord
  call assert_equal('ofirst riginal', getline(1))
  call assert_equal('second', s:Suggestion().text)
  doautocmd TextChangedI
  call assert_equal("\<Cmd>AICompleteAccept\<CR>", AcceptSuggestionOrTab())
  let g:llm_complete_command = ['python3', s:directory . '/completion-command.py', '0.05', 'next', '0']
  AICompleteAccept
  let request = s:Request()
  doautocmd TextChangedI
  call assert_true(s:IsActive(request), 'Acceptance event must not cancel next request')
  call s:Finished(request)
  call assert_equal('next', get(s:Suggestion(), 'text', ''))
endfunction

function! s:InsertStep(timer)
  if reltimefloat(reltime(s:insert_start)) > 3
    call assert_report('Timed out exercising insert-mode mappings, step ' . s:insert_step)
    call timer_stop(a:timer)
    call feedkeys("\<Esc>", 'nt')
    return
  endif
  let text = get(s:Suggestion(), 'text', '')
  if s:insert_step == 0 && text ==# 'one two'
    call assert_equal('i', mode())
    call feedkeys("\<Plug>(AICompleteAcceptWord)", 'mt')
    let s:insert_step = 1
  elseif s:insert_step == 1 && text ==# 'two'
    call assert_equal('one original', getline(1))
    call feedkeys("\<Plug>(AICompleteAccept)", 'mt')
    let s:insert_step = 2
  elseif s:insert_step == 2 && text ==# 'one two'
    call assert_equal('one twooriginal', getline(1))
    let s:insert_step = 3
    call timer_stop(a:timer)
    call feedkeys(s:insert_exit, 'nt')
  endif
endfunction

function! s:TestInsertMappings()
  let temporary_normal = "\<C-O>:call " . expand('<SID>') . "NoSuggestion()\<CR>\<Esc>"
  for exit_keys in ["\<Esc>", "\<C-C>", temporary_normal]
    call s:Reset()
    call cursor(1, 1)
    let g:llm_complete_command = ['python3', s:directory . '/completion-command.py', '0.05', 'one two', '0']
    let s:insert_start = reltime()
    let s:insert_step = 0
    let s:insert_exit = exit_keys
    let timer = timer_start(20, function('s:InsertStep'), {'repeat': -1})
    try
      call feedkeys("i\<Plug>(AICompleteSuggest)", 'mtx!')
      call assert_equal(3, s:insert_step)
      call s:NoSuggestion()
    finally
      call timer_stop(timer)
    endtry
  endfor
endfunction

function! s:TestOwnership()
  call s:Reset()
  let g:llm_complete_command = ['python3', s:directory . '/completion-command.py', '0.3', 'result', '0']
  AICompleteSuggest
  call assert_true(has_key(s:State(), 'job'), 'Start immediately without a queue phase')
  let request = s:Request()
  call assert_false(s:IsActive(copy(request)), 'Equal fields do not confer request ownership')
  AICompleteDismiss
  let replacement = s:Start(0.05, 'replacement', 0)
  call s:Call('RequestTimedOut', [request, request.timeout_timer])
  call s:Call('JobExited', [request, v:null, 0])
  call assert_true(s:IsActive(replacement), 'Late callbacks must not affect the replacement')
  call s:Finished(replacement)
endfunction

function! s:TestBoundsAndFallback()
  call s:Reset()
  call setline(1, map(range(1, 300), {_, number -> string(number)}))
  call cursor(150, 2)
  let context = s:Call('GetBufferContext', [s:Call('CurrentContext', [])])
  call assert_equal(202, len(context))
  call assert_equal('50', context[0])
  call assert_equal('1<@CURSOR@>50', context[100])
  call assert_equal('250', context[-2])
  call assert_equal('', context[-1])
  call cursor(300, 1)
  let context = s:Call('GetBufferContext', [s:Call('CurrentContext', [])])
  call assert_equal(102, len(context))
  call assert_equal('<@CURSOR@>300', context[-2])

  call s:Reset()
  call assert_equal("\<Tab>", AcceptSuggestionOrTab())
  AICompleteAccept
  call assert_equal('original', getline(1))
  call s:Show('stale')
  call cursor(1, 3)
  call assert_equal("\<Tab>", AcceptSuggestionOrTab())
  call s:NoSuggestion()
  call s:Show('stale')
  call setline(1, 'edited')
  AICompleteAccept
  call s:NoSuggestion()
  call assert_equal('edited', getline(1))
endfunction

function! s:TestFastExit()
  for attempt in range(20)
    call s:Reset()
    let g:llm_complete_command = ['/bin/echo', 'fast']
    AICompleteSuggest
    call s:Wait({-> empty(s:State())})
    call assert_equal('fast', get(s:Suggestion(), 'text', ''))
    call assert_equal([], timer_info(), 'Fast exit must not leave a timeout timer')
  endfor
endfunction

try
  call s:TestLifecycle()
  call s:TestOwnership()
  call s:TestFastExit()
  call s:TestBoundsAndFallback()
  call s:TestFiles()
  call s:TestOutput()
  call s:TestBlankGhostLines()
  call s:TestContext()
  call s:TestUnrelatedUnload()
  call s:TestAcceptance()
  call s:TestInsertMappings()
catch
  call add(v:errors, v:exception . ' at ' . v:throwpoint)
endtry
AICompleteDismiss
call assert_equal([], glob(s:temp_directory . '/*.llm-complete-*', 0, 1), 'No request files may leak, including startup failures')
call assert_equal([], timer_info(), 'No request timers may leak')
if !empty(v:errors)
  call writefile(v:errors, '/dev/stdout')
  cquit
endif
call writefile(['PASS: llm-complete regression tests'], '/dev/stdout')
qa!
