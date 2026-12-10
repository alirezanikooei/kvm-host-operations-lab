#!/usr/bin/env python3
"""Serve simulated exporter samples through the production scrape jobs."""

from http.server import BaseHTTPRequestHandler, HTTPServer


FIXTURES = {
    "/node": """\
# TYPE node_md_disks gauge
node_md_disks{device="md0",state="active"} 1
# TYPE node_md_disks_required gauge
node_md_disks_required{device="md0"} 2
# TYPE node_md_state gauge
node_md_state{device="md0",state="active"} 1
node_scrape_collector_success{collector="mdadm"} 1
kvm_lab_md_expected{device="md0"} 1
kvm_lab_domain_expected_running{domain="simulated-vm"} 1
""",
    "/libvirt": """\
# TYPE libvirt_up gauge
libvirt_up 1
libvirt_domains 1
# TYPE libvirt_domain_info_state gauge
libvirt_domain_info_state{domain="simulated-vm",state_desc="the domain is shut off"} 5
""",
}


class FixtureHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path not in FIXTURES:
            self.send_error(404)
            return
        metrics = FIXTURES[self.path].encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/plain; version=0.0.4; charset=utf-8")
        self.send_header("Content-Length", str(len(metrics)))
        self.end_headers()
        self.wfile.write(metrics)


if __name__ == "__main__":
    HTTPServer(("0.0.0.0", 8000), FixtureHandler).serve_forever()
