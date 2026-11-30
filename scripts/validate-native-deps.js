#!/usr/bin/env node
"use strict";

const Database = require("better-sqlite3");
const db = new Database(":memory:");
try {
  if (db.prepare("select 1 as ok").get().ok !== 1) {
    throw new Error("SQLite retornou resultado inesperado");
  }
} finally {
  db.close();
}
require("koffi");
console.log("Addons nativos SQLite e koffi carregados no Node portatil");
