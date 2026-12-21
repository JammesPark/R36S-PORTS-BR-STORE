-- Fixed-capacity FIFO; key by original font, exact translated text and width.
-- Do not retain large/dynamic content or entire port objects.
local M={}
function M.new(capacity)
  local c={entries={},next=1,count=0,capacity=capacity}
  function c:get(font,s,w,family,level,compute)
    if self.family~=family or self.level~=level then
      self.entries={};self.map={};self.next=1;self.count=0;self.family=family;self.level=level
    end
    if type(s)~="string" or #s>256 or type(w)~="number" or w~=w then return compute() end
    local byfont=self.map and self.map[font]
    if self.count==0 then self.map={};byfont=nil end
    local key=tostring(w).."\0"..s
    local hit=byfont and byfont[key]
    if hit then return hit.f,hit.s end
    local f,display=compute()
    local previous=self.entries[self.next]
    if previous then
      local bucket=self.map[previous.font]
      bucket[previous.key]=nil
      if not next(bucket) then self.map[previous.font]=nil end
    else self.count=self.count+1 end
    byfont=self.map[font] or {};self.map[font]=byfont
    local e={font=font,key=key,f=f,s=display}
    byfont[key]=e;self.entries[self.next]=e;self.next=self.next%self.capacity+1
    return f,display
  end
  return c
end
return M
