"""Capture Alertmanager only after both fixture alerts are visible."""

import shutil
import sys

from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.firefox.service import Service
from selenium.webdriver.support.ui import WebDriverWait


options = webdriver.FirefoxOptions()
options.add_argument("--headless")
driver = shutil.which("geckodriver")
if driver is None:
    raise SystemExit("Install geckodriver to capture a screenshot.")

with webdriver.Firefox(service=Service(executable_path=driver), options=options) as browser:
    browser.set_window_size(1280, 850)
    browser.get("http://127.0.0.1:19093/#/alerts")
    names = ("HostRaidDegraded", "ExpectedVmUnavailable")

    def both_alerts_are_visible(page):
        body = page.find_element(By.TAG_NAME, "body").text
        return all(name in body for name in names)

    WebDriverWait(browser, 25).until(both_alerts_are_visible)
    if not browser.save_screenshot(sys.argv[1]):
        raise SystemExit("Could not save Alertmanager screenshot.")
