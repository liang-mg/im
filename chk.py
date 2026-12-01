#!/usr/bin/env python3
import sqlite3
p='/www/server/panel/data/db/site.db'
c=sqlite3.connect(p)
for row in c.execute("SELECT name FROM sqlite_master WHERE type='table'"):
    print('TABLE:', row[0])
