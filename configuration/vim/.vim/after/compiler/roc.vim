" Vim compiler for Roc: type/parse check
if exists("current_compiler")
  finish
endif
let current_compiler = "roc"

CompilerSet makeprg=roc\ check\ %
CompilerSet errorformat=%E──\ ✗\ %m\ %*[\─]\ %f:%l:%c,%W──\ ●\ %m\ %*[\─]\ %f:%l:%c
