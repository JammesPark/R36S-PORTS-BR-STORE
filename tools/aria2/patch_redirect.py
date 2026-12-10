#!/usr/bin/env python3
from pathlib import Path
import sys
p=Path(sys.argv[1])
s=p.read_text()
anchor="  return parseUri(redirectedUri);\n}"
assert s.count(anchor)==1
s=s.replace(anchor,'''  // ROM STORE: HTTPS may only redirect to HTTPS.
  if (getProtocol() == "https" &&
      !util::startsWith(redirectedUri, "https://")) {
    return false;
  }
  return parseUri(redirectedUri);
}''')
p.write_text(s)

# Aria2 1.37 loads the RC4 legacy provider even without BitTorrent.
# Make that dependency conditional on BitTorrent, retaining mandatory
# initialization of the default provider for TLS.
p=p.with_name("Platform.cc")
s=p.read_text()
anchor='''  // RC4 is in the legacy provider.
  legacy_provider_ = OSSL_PROVIDER_load(nullptr, "legacy");
  if (!legacy_provider_) {
    throw DL_ABORT_EX("OSSL_PROVIDER_load 'legacy' failed.");
  }'''
assert s.count(anchor)==1
s=s.replace(anchor,"#    ifdef ENABLE_BITTORRENT\n"+anchor+"\n#    endif")
p.write_text(s)

# Upstream proxy help is a syntax illustration, not embedded credentials.
# Change only the verified literal, rather than exempting binary data from
# the package credential scanner. Proxy parsing remains unchanged.
p=p.with_name("OptionHandlerImpl.cc")
s=p.read_text()
anchor='return "[http://][USER:PASSWORD@]HOST[:PORT]";'
assert s.count(anchor)==1
s=s.replace(anchor,'return "HOST[:PORT] (optional HTTP scheme and user/password authentication)";')
p.write_text(s)
