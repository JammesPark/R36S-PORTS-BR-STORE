-- Pure geometry for controller legends; keeps the last key inside the viewport.
local M = {}
function M.width(items, first, last, pad, gap)
  local n=pad
  for i=first,last do
    local it=items[i]
    n=n+it.key+4+it.text+(i<last and gap or 0)
  end
  return n
end
function M.plan(items, maxx, pad, gap)
  local n=#items
  if M.width(items,1,n,pad,gap)<=maxx then return {{first=1,last=n}}, true end
  local cut,best
  for i=1,n-1 do
    local w1=M.width(items,1,i,pad,gap)
    local w2=M.width(items,i+1,n,pad,gap)
    local size=math.max(w1,w2)
    if not best or size<best then cut,best=i,size end
  end
  if cut then return {{first=1,last=cut},{first=cut+1,last=n}},best<=maxx end
  return {{first=1,last=n}},false
end
function M.budgets(items,row,maxx,pad,gap)
  local fixed,total=pad,0
  for i=row.first,row.last do
    fixed=fixed+items[i].key+4+(i<row.last and gap or 0)
    total=total+items[i].text
  end
  local ratio=total>0 and math.min(1,math.max(0,maxx-fixed)/total) or 1
  local result={}
  for i=row.first,row.last do result[i]=math.floor(items[i].text*ratio) end
  return result
end
return M
