# Source after m2.sh. fk <label> <cmd...>: runs one capped command with the fake GitHub server for acme/forkpin.
FAKE_STATE=$E/fake; export FAKE_STATE
mkdir -p $E/fakebin; cp $T/research/reify-own-pin-e2e/curl-shim.sh $E/fakebin/curl
fk() {
  rm -f $FAKE_STATE/http.port
  python3 -I $T/research/reify-own-pin-e2e/fakehttp.py $FAKE_STATE/http $FAKE_STATE $FAKE_STATE & local srv=$!
  while [ ! -s $FAKE_STATE/http.port ]; do sleep 0.05; done
  TALON_GITHUB_API=http://127.0.0.1:$(cat $FAKE_STATE/http.port)/api PATH=$E/fakebin:$PATH m "$@"
  kill $srv; wait $srv 2>/dev/null
  echo "--- fake http log:"; cat $FAKE_STATE/http.log; : > $FAKE_STATE/http.log
}
