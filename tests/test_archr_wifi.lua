package.path="src/?.lua;src/?/init.lua;"..package.path
local backend="archr"
local missing_helper=false
local wrapper_failed=false
local invalid_detail=false
local getenv=os.getenv
os.getenv=function(key)
 if key=="R36SBR_NATIVE_LD_CAPTURED" then return "1" end
 if key=="R36SBR_NATIVE_LD_SET" then return "1" end
 if key=="R36SBR_NATIVE_LD_PATH" then return "/firmware/lib" end
 return getenv(key)
end
local commands={}
local U={}
function U.exec_ok(cmd)
 if cmd:find("test -x /usr/bin/iwd_get-networks",1,true) then return backend=="archr" end
 if cmd:find("command -v iwd_get-networks",1,true) and missing_helper then return false end
 if cmd:find("pidof iwd",1,true) then return backend=="archr" end
 if cmd:find("command -v nmcli",1,true) then return backend=="nmcli" end
 return backend=="archr" and cmd:find("command -v",1,true)~=nil
end
function U.trim(s) return (s:gsub("^%s+",""):gsub("%s+$","")) end
function U.shq(s) return "'"..tostring(s):gsub("'","'\\''").."'" end
local native_rc=0
function U.read_file(path) if path=="/etc/resolv.conf" then return "nameserver 1.1.1.1\n" end;return tostring(native_rc) end
local ssid="Casa Wi-Fi"
function U.capture(cmd)
 commands[#commands+1]=cmd
 if cmd:find("ls -1 /sys/class/net",1,true) then return "eth0\nwlan0\n" end
 if cmd:find("device 'wlan0' show",1,true) then return "Powered on\n__EXIT:0\n" end
 if cmd:find("station 'wlan0' show",1,true) then return "State connected\nConnected network "..ssid.."\n__EXIT:0\n" end
 if cmd:find("ip -4 -o addr",1,true) then return "2: wlan0 inet 192.168.1.12/24\n" end
 if cmd:find("scanlist --detail",1,true) and wrapper_failed then return "Casa Wi-Fi\n__EXIT:0\n" end
 if cmd:find("iwd_get-networks --detail",1,true) then
  if invalid_detail then return "Casa Wi-Fi\n__EXIT:0\n" end
  return "Casa Wi-Fi\twpa2\t80\t1\t1\n__EXIT:0\n"
 end
 if cmd:find("scanlist --detail",1,true) then return "Casa Wi-Fi\twpa2\t80\t1\t1\nPublica\topen\t50\t0\t0\n__EXIT:0\n" end
 if cmd:find("python3 -c",1,true) then return "Casa Wi-Fi\nOutra rede\n__EXIT:0\n" end
 if cmd:find("connect ",1,true) or cmd:find("forget ",1,true) or cmd:find("disconnect",1,true) then return "__EXIT:0\n" end
 if cmd:find("general status",1,true) then return "running\n__EXIT:0\n" end
 if cmd:find("radio wifi",1,true) then return "enabled\n__EXIT:0\n" end
 return "__EXIT:0\n"
end
package.loaded["lib.util"]=U
love={timer={sleep=function() end}}
local A=require("core.wifi_archr")
local W=require("core.wifi")
assert(W.backend()=="archr")
local st=W.status();assert(st.available and st.running and st.connected and st.ip=="192.168.1.12")
local list=W.scan("wlan0");assert(#list==2 and list[1].ssid==ssid and list[1].security=="WPA2" and list[2].security=="")
missing_helper=true
assert(W.backend()=="archr", "absolute native helper should work when absent from PATH")
wrapper_failed=true
local fallback=W.scan("wlan0")
assert(#fallback==1 and fallback[1].security=="WPA2", "fallback must preserve security")
invalid_detail=true
assert(W.scan("wlan0")==nil, "plain SSIDs must never be interpreted as open networks")
invalid_detail=false;wrapper_failed=false;missing_helper=false
assert(commands[1]:find("LD_LIBRARY_PATH='/firmware/lib'",1,true), "native commands must restore firmware libraries")
local parsed=A.parse_scan("A\\\\B\twpa3\t110\t0\t1\nBad\\nSSID\topen\t20\t0\t0\nX\t8021x\t40\t0\t0")
assert(#parsed==2 and parsed[1].ssid=="A\\B" and parsed[1].signal==100 and parsed[2].security=="802.1X")
local saved=W.saved();assert(#saved==2 and saved[1].active and saved[1].uuid==ssid)
assert(W.reconnect(ssid,"wlan0").ok)
assert(not W.reconnect("Wrong network","wlan0").ok)
assert(W.disconnect("wlan0"));assert(W.forget("Outra rede"))
assert(not W.forget("-bad"))
assert(W.connect({ssid="Corp",security="802.1X"},{iface="wlan0"}).state=="enterprise")
local pipe=io.popen
local input
io.popen=function(cmd,mode)
 assert(mode=="w" and not cmd:find("TESTSECRET",1,true))
 return {write=function(_,...) input=table.concat({...});return true end,close=function() return true end}
end
assert(W.connect({ssid=ssid,security="WPA2"},{iface="wlan0",psk="TESTSECRET"}).ok)
assert(input==ssid.."\nTESTSECRET\n")
native_rc=1
assert(not W.connect({ssid=ssid,security="WPA2"},{iface="wlan0",psk="TESTSECRET"}).ok, "failed native join must not accept old association")
io.popen=pipe
os.getenv=getenv
backend="nmcli"
assert(W.backend()=="nmcli")
st=W.status();assert(st.backend=="nmcli" and st.available and st.running)
backend="none"
st=W.status();assert(not st.available)
print("ArchR native Wi-Fi adapter, saved profiles, verified connection and NetworkManager fallback: OK")
