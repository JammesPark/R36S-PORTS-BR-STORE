from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
# Bring the historical fixture in line with the stable 0.7.2 interfaces:
# no saved partial directory in the mocked filesystem; installer.start reports
# failure as (false, message), which the queue already handles.
a='love={filesystem={read='
assert s.count(a)==1
s=s.replace(a,'love={filesystem={getInfo=function()return nil end,read=')
a='I.start=function()error("private details")end'
assert s.count(a)==1
s=s.replace(a,'I.start=function()return false,"Erro interno." end')
p.write_text(s)
