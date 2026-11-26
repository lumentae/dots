// Imaged Folders v2.0.0 | MIT | original (c) 2023 SunsetTechuila
"use strict";
(() => {
  // src/image.ts
  var COVER_SIZE = 384;
  var JPEG_QUALITY = 0.85;
  async function toSquareCover(file) {
    const bitmap = await createImageBitmap(file);
    try {
      const side = Math.min(bitmap.width, bitmap.height);
      const size = Math.min(COVER_SIZE, side);
      const canvas = document.createElement("canvas");
      canvas.width = size;
      canvas.height = size;
      const context = canvas.getContext("2d");
      if (!context) throw new Error("Canvas 2D context unavailable");
      context.imageSmoothingQuality = "high";
      context.drawImage(
        bitmap,
        (bitmap.width - side) / 2,
        (bitmap.height - side) / 2,
        side,
        side,
        0,
        0,
        size,
        size
      );
      return await new Promise((resolve, reject) => {
        canvas.toBlob(
          (blob) => blob ? resolve(blob) : reject(new Error("Image encoding failed")),
          "image/jpeg",
          JPEG_QUALITY
        );
      });
    } finally {
      bitmap.close();
    }
  }

  // src/log.ts
  var PREFIX = "[imaged-folders]";
  var warned = /* @__PURE__ */ new Set();
  function warnOnce(key, ...details) {
    if (warned.has(key)) return;
    warned.add(key);
    console.warn(PREFIX, key, ...details);
  }
  function warn(...details) {
    console.warn(PREFIX, ...details);
  }

  // src/storage.ts
  var DB_NAME = "imaged-folders";
  var STORE = "images";
  var LEGACY_PREFIX = "folder-image:";
  var dbPromise = null;
  function openDb() {
    dbPromise ??= new Promise((resolve, reject) => {
      const request = indexedDB.open(DB_NAME, 1);
      request.onupgradeneeded = () => request.result.createObjectStore(STORE);
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
    });
    return dbPromise;
  }
  function run(mode, fn) {
    return openDb().then(
      (db) => new Promise((resolve, reject) => {
        const tx = db.transaction(STORE, mode);
        const request = fn(tx.objectStore(STORE));
        tx.oncomplete = () => resolve(request.result);
        tx.onerror = () => reject(tx.error);
        tx.onabort = () => reject(tx.error);
      })
    );
  }
  var putImage = (id, blob) => run("readwrite", (s) => s.put(blob, id)).then(() => void 0);
  var deleteImage = (id) => run("readwrite", (s) => s.delete(id)).then(() => void 0);
  var clearImages = () => run("readwrite", (s) => s.clear()).then(() => void 0);
  async function getAllImages() {
    const [keys, values] = await Promise.all([
      run("readonly", (s) => s.getAllKeys()),
      run("readonly", (s) => s.getAll())
    ]);
    return new Map(keys.map((key, i) => [String(key), values[i]]));
  }
  async function dataUrlToBlob(dataUrl) {
    return (await fetch(dataUrl)).blob();
  }
  function blobToDataUrl(blob) {
    return new Promise((resolve, reject) => {
      const reader = new FileReader();
      reader.onload = () => resolve(reader.result);
      reader.onerror = () => reject(reader.error);
      reader.readAsDataURL(blob);
    });
  }
  async function migrateFromLocalStorage() {
    const legacyKeys = [];
    for (let i = 0; i < localStorage.length; i += 1) {
      const key = localStorage.key(i);
      if (key?.startsWith(LEGACY_PREFIX)) legacyKeys.push(key);
    }
    let moved = 0;
    for (const key of legacyKeys) {
      try {
        const dataUrl = localStorage.getItem(key);
        if (dataUrl?.startsWith("data:image/")) {
          await putImage(key.slice(LEGACY_PREFIX.length), await dataUrlToBlob(dataUrl));
          moved += 1;
        }
        localStorage.removeItem(key);
      } catch (error) {
        warn(`could not migrate ${key}`, error);
      }
    }
    return moved;
  }

  // src/backup.ts
  var FORMAT = "imaged-folders-backup";
  async function buildBackup(images, names) {
    const backup = { format: FORMAT, version: 1, exportedAt: (/* @__PURE__ */ new Date()).toISOString(), images: {} };
    for (const [id, blob] of images) {
      backup.images[id] = { name: names.get(id), image: await blobToDataUrl(blob) };
    }
    return new Blob([JSON.stringify(backup, null, 2)], { type: "application/json" });
  }
  function downloadBlob(blob, filename) {
    const url = URL.createObjectURL(blob);
    const link = document.createElement("a");
    link.href = url;
    link.download = filename;
    document.body.append(link);
    link.click();
    link.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1e4);
  }
  async function parseBackup(file) {
    const data = JSON.parse(await file.text());
    if (data.format !== FORMAT || typeof data.images !== "object" || !data.images)
      throw new Error("Not an Imaged Folders backup file");
    const result = /* @__PURE__ */ new Map();
    for (const [id, entry] of Object.entries(data.images)) {
      if (!/^[0-9a-zA-Z]+$/.test(id) || typeof entry?.image !== "string" || !entry.image.startsWith("data:image/"))
        continue;
      result.set(id, await toSquareCover(await dataUrlToBlob(entry.image)));
    }
    return result;
  }

  // src/dom.ts
  var ROW_SELECTOR = '[aria-labelledby*=":folder:"]';
  var IMAGE_AREA_SELECTOR = ".x-entityImage-imageContainer, .main-cardImage-imageWrapper";
  var PAINTED_ATTR = "data-imaged-folder";
  var RELATIVE_ATTR = "data-imaged-folder-relative";
  var IMG_CLASS = "imaged-folders-img";
  var STYLE = `
[${RELATIVE_ATTR}] { position: relative; }
[${PAINTED_ATTR}] > svg { visibility: hidden; }
.${IMG_CLASS} {
  position: absolute; inset: 0; width: 100%; height: 100%;
  object-fit: cover; pointer-events: none;
}`;
  function rowFolderId(row) {
    const label = row.getAttribute("aria-labelledby") ?? "";
    const match = /^(?:listrow|card)-title-\S*:folder:([0-9a-zA-Z]+)(?:\s|$)/.exec(label);
    return match?.[1];
  }
  function findPlaceholder(row) {
    const area = row.querySelector(IMAGE_AREA_SELECTOR);
    if (!area) return null;
    const painted = area.querySelector(`[${PAINTED_ATTR}]`);
    if (painted) return painted;
    if (area.querySelector(`img:not(.${IMG_CLASS})`)) return null;
    for (const svg of area.querySelectorAll("svg")) {
      if (!svg.closest("button, .main-playButton-PlayButton")) return svg.parentElement;
    }
    warnOnce("folder row has an image area but no placeholder SVG; Spotify's markup may have changed");
    return null;
  }
  function paint(placeholder, folderId, url) {
    let img = placeholder.querySelector(`:scope > img.${IMG_CLASS}`);
    if (!img) {
      img = document.createElement("img");
      img.className = IMG_CLASS;
      img.alt = "";
      img.draggable = false;
      img.setAttribute("aria-hidden", "true");
      placeholder.append(img);
    }
    if (img.getAttribute("src") !== url) img.src = url;
    const area = placeholder.closest(IMAGE_AREA_SELECTOR);
    const radius = area ? getComputedStyle(area).borderRadius : "";
    if (img.style.borderRadius !== radius) img.style.borderRadius = radius;
    if (!placeholder.hasAttribute(RELATIVE_ATTR) && getComputedStyle(placeholder).position === "static")
      placeholder.setAttribute(RELATIVE_ATTR, "");
    placeholder.setAttribute(PAINTED_ATTR, folderId);
  }
  function unpaint(placeholder) {
    placeholder.querySelector(`:scope > img.${IMG_CLASS}`)?.remove();
    placeholder.removeAttribute(PAINTED_ATTR);
    placeholder.removeAttribute(RELATIVE_ATTR);
  }
  function createPainter(lookup2, expectRows) {
    let scheduled = false;
    let sawAnyRow = false;
    function pass() {
      scheduled = false;
      for (const placeholder of document.querySelectorAll(`[${PAINTED_ATTR}]`)) {
        const row = placeholder.closest(ROW_SELECTOR);
        const id = row && rowFolderId(row);
        if (!id || id !== placeholder.getAttribute(PAINTED_ATTR) || !lookup2(id)) unpaint(placeholder);
      }
      for (const row of document.querySelectorAll(ROW_SELECTOR)) {
        const id = rowFolderId(row);
        if (!id) continue;
        sawAnyRow = true;
        const url = lookup2(id);
        if (!url) continue;
        const placeholder = findPlaceholder(row);
        if (placeholder) paint(placeholder, id, url);
      }
    }
    function schedule() {
      if (scheduled) return;
      scheduled = true;
      requestAnimationFrame(pass);
    }
    function start() {
      const style = document.createElement("style");
      style.id = "imaged-folders-style";
      style.textContent = STYLE;
      document.head.append(style);
      new MutationObserver(schedule).observe(document.body, {
        childList: true,
        subtree: true,
        attributes: true,
        attributeFilter: ["aria-labelledby"]
      });
      schedule();
      setTimeout(() => {
        if (!sawAnyRow && expectRows() && document.querySelector(".main-yourLibraryX-libraryRootlist"))
          warnOnce(`no folder rows matched ${ROW_SELECTOR}; Spotify's markup may have changed`);
      }, 15e3);
    }
    return { start, repaint: schedule };
  }

  // src/rootlist.ts
  function folderIdFromUri(uri) {
    return /:folder:([0-9a-zA-Z]+)$/.exec(uri)?.[1];
  }
  function imageUriToUrl(uri) {
    if (uri.startsWith("https://")) return uri;
    if (uri.startsWith("spotify:image:")) return `https://i.scdn.co/image/${uri.slice(14)}`;
    if (uri.startsWith("spotify:mosaic:")) return `https://mosaic.scdn.co/300/${uri.slice(15).split(":").join("")}`;
    return void 0;
  }
  function firstCover(items) {
    for (const item of items ?? []) {
      if (item.type === "playlist") {
        const url = item.images?.[0] && imageUriToUrl(item.images[0].url);
        if (url) return url;
      } else if (item.type === "folder") {
        const nested = firstCover(item.items);
        if (nested) return nested;
      }
    }
    return void 0;
  }
  async function fetchFolders() {
    const api = Spicetify.Platform?.RootlistAPI;
    if (!api?.getContents) {
      warnOnce("Spicetify.Platform.RootlistAPI.getContents is missing; folder cleanup and cover fallback are off");
      return null;
    }
    try {
      const root = await api.getContents();
      if (!Array.isArray(root?.items)) return null;
      if (typeof root.totalItemCount === "number" && root.items.length < root.totalItemCount) return null;
      const folders2 = /* @__PURE__ */ new Map();
      const walk = (items) => {
        for (const item of items) {
          if (item.type !== "folder") continue;
          const id = folderIdFromUri(item.uri);
          if (id) folders2.set(id, { id, name: item.name ?? id, firstCover: firstCover(item.items) });
          walk(item.items ?? []);
        }
      };
      walk(root.items);
      return folders2;
    } catch (error) {
      warnOnce("RootlistAPI.getContents failed", error);
      return null;
    }
  }

  // src/app.ts
  var FALLBACK_KEY = "imaged-folders:first-cover-fallback";
  var imageUrls = /* @__PURE__ */ new Map();
  var imageBlobs = /* @__PURE__ */ new Map();
  var folders = null;
  var useFallback = readFlag(FALLBACK_KEY);
  function readFlag(key) {
    try {
      return localStorage.getItem(key) === "1";
    } catch {
      return false;
    }
  }
  function lookup(id) {
    return imageUrls.get(id) ?? (useFallback ? folders?.get(id)?.firstCover : void 0);
  }
  var painter = createPainter(lookup, () => (folders?.size ?? 0) > 0);
  function setCached(id, blob) {
    const old = imageUrls.get(id);
    if (old) URL.revokeObjectURL(old);
    if (blob) {
      imageBlobs.set(id, blob);
      imageUrls.set(id, URL.createObjectURL(blob));
    } else {
      imageBlobs.delete(id);
      imageUrls.delete(id);
    }
    painter.repaint();
  }
  function text(key, fallback) {
    try {
      const value = Spicetify.Locale?.get(key);
      return typeof value === "string" && value && value !== key ? value : fallback;
    } catch {
      return fallback;
    }
  }
  function pickFile(accept) {
    return new Promise((resolve) => {
      const input = document.createElement("input");
      input.type = "file";
      input.accept = accept;
      input.onchange = () => resolve(input.files?.[0]);
      input.oncancel = () => resolve(void 0);
      input.click();
    });
  }
  async function chooseImage(id) {
    const file = await pickFile("image/png,image/jpeg,image/webp,image/avif,image/gif");
    if (!file) return;
    try {
      const cover = await toSquareCover(file);
      await putImage(id, cover);
      setCached(id, cover);
    } catch (error) {
      warn("could not set folder image", error);
      Spicetify.showNotification(text("playlist.edit-details.error.file-upload-failed", "Failed to upload image."), true);
    }
  }
  async function removeImage(id) {
    try {
      await deleteImage(id);
      setCached(id, void 0);
    } catch (error) {
      warn("could not remove folder image", error);
    }
  }
  async function exportImages() {
    if (imageBlobs.size === 0) {
      Spicetify.showNotification("Imaged Folders: no folder images to export");
      return;
    }
    const names = new Map([...folders?.values() ?? []].map((f) => [f.id, f.name]));
    const blob = await buildBackup(imageBlobs, names);
    downloadBlob(blob, `imaged-folders-${(/* @__PURE__ */ new Date()).toISOString().slice(0, 10)}.json`);
    Spicetify.showNotification(`Imaged Folders: exported ${imageBlobs.size} image(s)`);
  }
  async function importImages() {
    const file = await pickFile("application/json,.json");
    if (!file) return;
    try {
      const images = await parseBackup(file);
      for (const [id, blob] of images) {
        await putImage(id, blob);
        setCached(id, blob);
      }
      Spicetify.showNotification(`Imaged Folders: imported ${images.size} image(s)`);
    } catch (error) {
      warn("import failed", error);
      Spicetify.showNotification(`Imaged Folders: import failed (${String(error)})`, true);
    }
  }
  function registerMenus() {
    const { ContextMenu, Menu, URI } = Spicetify;
    const isFolderUri = (uri) => Boolean(uri) && (URI?.isFolder ? URI.isFolder(uri) : Boolean(folderIdFromUri(uri)));
    const idOf = (uris) => uris.length === 1 && isFolderUri(uris[0]) ? folderIdFromUri(uris[0]) : void 0;
    new ContextMenu.Item(
      text("choose_photo", "Choose photo"),
      (uris) => {
        const id = idOf(uris);
        if (id) void chooseImage(id);
      },
      (uris) => Boolean(idOf(uris)),
      "edit"
    ).register();
    new ContextMenu.Item(
      text("playlist.edit-details.remove-photo", "Remove photo"),
      (uris) => {
        const id = idOf(uris);
        if (id) void removeImage(id);
      },
      (uris) => {
        const id = idOf(uris);
        return Boolean(id && imageUrls.has(id));
      },
      "x"
    ).register();
    if (!Menu?.SubMenu) {
      warnOnce("Spicetify.Menu.SubMenu is missing; export/import menu not added");
      return;
    }
    const fallbackItem = new Menu.Item("Use first playlist's cover when no image is set", useFallback, async (self) => {
      useFallback = !useFallback;
      self.setState(useFallback);
      try {
        localStorage.setItem(FALLBACK_KEY, useFallback ? "1" : "0");
      } catch {
      }
      if (useFallback) folders = await fetchFolders() ?? folders;
      painter.repaint();
    });
    new Menu.SubMenu("Imaged Folders", [
      new Menu.Item("Export folder images", false, () => void exportImages()),
      new Menu.Item("Import folder images", false, () => void importImages()),
      fallbackItem
    ]).register();
  }
  async function cleanUpDeletedFolders() {
    if (!folders) return;
    for (const id of [...imageBlobs.keys()]) {
      if (!folders.has(id)) {
        await deleteImage(id);
        setCached(id, void 0);
      }
    }
  }
  async function waitForSpicetify() {
    const ready = () => {
      const S = globalThis.Spicetify;
      return Boolean(S?.ContextMenu?.Item && S.Menu && S.Platform && S.Locale && document.body);
    };
    for (let i = 0; i < 100 && !ready(); i += 1) await new Promise((r) => setTimeout(r, 100));
    return ready();
  }
  async function main() {
    if (!await waitForSpicetify()) {
      warn("Spicetify APIs did not become available; extension not started");
      return;
    }
    try {
      const migrated = await migrateFromLocalStorage();
      if (migrated) console.info(`[imaged-folders] moved ${migrated} image(s) from localStorage to IndexedDB`);
      for (const [id, blob] of await getAllImages()) setCached(id, blob);
    } catch (error) {
      warn("could not read stored images", error);
    }
    registerMenus();
    painter.start();
    folders = await fetchFolders();
    painter.repaint();
    await cleanUpDeletedFolders();
  }
  Object.assign(globalThis, {
    __imagedFolders: {
      wipe: async () => {
        await clearImages();
        for (const id of [...imageUrls.keys()]) setCached(id, void 0);
      },
      count: () => imageBlobs.size
    }
  });
  main().catch((error) => warn("startup failed", error));
})();
