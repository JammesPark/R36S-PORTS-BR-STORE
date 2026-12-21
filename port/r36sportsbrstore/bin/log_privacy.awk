# Native stderr/stdout; line-preserving filter for diagnostic output.
{
 s=$0
 gsub(/\r/," ",s)
 if (s ~ /-----BEGIN .*PRIVATE KEY-----/) private=1
 if (private) { print "[redacted]"; if (s ~ /-----END .*PRIVATE KEY-----/) private=0; fflush(); next }
 low=tolower(s)
 if (match(low,/(^|[^a-z0-9_])(authorization|proxy-authorization|cookie|set-cookie|[a-z0-9_-]*token|[a-z0-9_-]*password|passwd|passphrase|senha|psk|ssid|user(name)?|api[_-]?key|x-api-key|[a-z0-9_-]*secret|private[_-]?key|serial(number)?|device[_-]?id|installation(id)?|uuid|mac(address)?|email|ip(address)?)["']?[[:space:]]*[:=]/)) s=substr(s,1,RSTART-1) " [redacted]"
 low=tolower(s)
 if (match(low,/(^|[^a-z0-9_])(bearer|basic|pass|psk|senha|password|passwd|passphrase|token)[[:space:]]+/)) s=substr(s,1,RSTART-1) " [redacted]"
 gsub(/[a-zA-Z][a-zA-Z0-9+.-]*:\/\/[^[:space:]<>"']+/,"[URL]",s)
 gsub(/[a-zA-Z0-9._+%-]+@[a-zA-Z0-9.%-]+\.[a-zA-Z]+/,"[redacted]",s)
 gsub(/[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/,"[redacted]",s)
 gsub(/[[:xdigit:]][[:xdigit:]]:[[:xdigit:]][[:xdigit:]]:[[:xdigit:]][[:xdigit:]]:[[:xdigit:]][[:xdigit:]]:[[:xdigit:]][[:xdigit:]]:[[:xdigit:]][[:xdigit:]]/,"[redacted]",s)
 gsub(/[[:xdigit:]]*:[[:xdigit:]]*:[[:xdigit:]]*:[[:xdigit:]:]*/,"[redacted]",s)
 gsub(/[[:xdigit:]]*::[[:xdigit:]:]*/,"[redacted]",s)
 gsub(/[[:xdigit:]]+[[:xdigit:]]-[[:xdigit:]]+[[:xdigit:]]-[[:xdigit:]]+[[:xdigit:]]-[[:xdigit:]]+[[:xdigit:]]-[[:xdigit:]]+[[:xdigit:]]/,"[redacted]",s)
 gsub(/\/home\/[^\/[:space:]]+/,"/home/[redacted]",s)
 gsub(/\/Users\/[^\/[:space:]]+/,"/Users/[redacted]",s)
 gsub(/gh[pousr]_[a-zA-Z0-9_]+|github_pat_[a-zA-Z0-9_]+|xox[a-zA-Z]-[a-zA-Z0-9-]+/,"[redacted]",s)
 print s; fflush()
}
