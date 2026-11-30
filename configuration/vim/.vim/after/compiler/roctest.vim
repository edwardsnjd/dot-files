" Vim compiler for Roc: run tests
if exists("current_compiler")
  finish
endif
let current_compiler = "roctest"

CompilerSet makeprg=roc\ test\ %
CompilerSet errorformat=%E──\ ✗\ %m\ %*[\─]\ %f:%l:%c,%W──\ ●\ %m\ %*[\─]\ %f:%l:%c
