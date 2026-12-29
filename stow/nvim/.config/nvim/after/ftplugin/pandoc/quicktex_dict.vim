source ~/.pandoc/snippets/quicktex_dict.vim

if !exists('g:enable_quicktex')
  let g:enable_quicktex = 1
  try
    call AssignExpander()
  finally
    unlet g:enable_quicktex
  endtry
endif
