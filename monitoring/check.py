"""Verify provisioned local monitoring using the local admin secret without logging it."""
import base64
import json
from pathlib import Path
import time
from urllib.error import URLError
from urllib.parse import urlencode
from urllib.request import Request, urlopen

password = Path(__file__).with_name("runtime").joinpath("grafana").read_bytes().strip()
auth = "Basic " + base64.b64encode(b"admin:" + password).decode()


def grafana(path):
    req = Request("http://127.0.0.1:3100/api/" + path, headers={"Authorization": auth})
    with urlopen(req, timeout=5) as response:
        return json.load(response)


for attempt in range(25):
    try:
        dashboard = grafana("dashboards/uid/xch-platform")["dashboard"]
        source = grafana("datasources/uid/xch")
        if source["type"] != "marcusolsson-json-datasource":
            raise SystemExit("Incorrect dashboard connector")
        target = dashboard["panels"][0]["targets"][0]
        params = dict(target["params"])
        end = int(time.time())
        params.update(start=end-180, end=end)
        query = grafana("datasources/proxy/uid/xch" + target["urlPath"] + "?" + urlencode(params))
        if dashboard["panels"] and any(
            item["metric"].get("job") == "prometheus" and item["values"][-1][1] == "1"
            for item in query["data"]["result"]
        ):
            print("Grafana dashboard and Prometheus self-scrape passed")
            break
    except (URLError, ConnectionError, TimeoutError, KeyError):
        pass
    time.sleep(3)
else:
    raise SystemExit("Grafana dashboard or Prometheus query failed")
