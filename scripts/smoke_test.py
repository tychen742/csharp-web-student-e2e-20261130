import http.cookiejar, html, os, re, subprocess, sys, tempfile, time, urllib.parse, urllib.request

base = "http://127.0.0.1:5089"
environment = dict(os.environ)
with tempfile.TemporaryDirectory() as data:
    environment["DataPath"] = data
    opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
    def get(path):
        return opener.open(base + path).read().decode()
    def post(path, fields):
        page = get(path)
        token = html.unescape(re.search(r'name="__RequestVerificationToken"[^>]*value="([^"]+)"', page).group(1))
        fields["__RequestVerificationToken"] = token
        return opener.open(base + path, urllib.parse.urlencode(fields).encode()).read().decode()
    def start():
        process = subprocess.Popen([sys.argv[1], "--urls", base], env=environment, stdout=subprocess.DEVNULL)
        for attempt in range(100):
            try:
                get("/health")
                return process
            except OSError:
                if process.poll() is not None: raise RuntimeError("App exited")
                time.sleep(.1)
        process.terminate()
        raise RuntimeError("App failed to start")
    process = start()
    try:
        assert "50.00" in get("/?quantity=4")
        assert "Workshop kit" in get("/inventory")
        page = post("/inventory/edit", {"Product.Name":"Smoke product", "Product.Quantity":"7", "Product.Price":"3.25"})
        assert "Smoke product" in page
        with __import__("sqlite3").connect(data + "/inventory.db") as connection:
            product_id = connection.execute("SELECT Id FROM Products WHERE Name = ?", ("Smoke product",)).fetchone()[0]
        page = post(f"/inventory/edit/{product_id}", {"Product.Name":"Updated smoke product", "Product.Quantity":"9", "Product.Price":"4.50"})
        assert "Updated smoke product" in page
        page = post(f"/inventory/edit/{product_id}", {"Product.Name":"Invalid product", "Product.Quantity":"-1", "Product.Price":"4.50"})
        assert "validation-summary-errors" in page
        try:
            opener.open(base + "/inventory/edit", b"Product.Name=NoToken")
            raise AssertionError("Missing antiforgery token accepted")
        except urllib.error.HTTPError as error:
            assert error.code == 400
        process.terminate(); process.wait(timeout=10)
        process = start()
        assert "Updated smoke product" in get("/inventory")
        page = post(f"/inventory/delete/{product_id}", {})
        assert "Updated smoke product" not in page
        print("PASS: SQLite create/read/update/delete, validation, antiforgery, and restart persistence")
    finally:
        process.terminate(); process.wait(timeout=10)
