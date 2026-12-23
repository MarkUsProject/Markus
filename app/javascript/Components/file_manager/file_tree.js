/* Helpers for the file manager's keys and the tree of rows it shows.
 *
 * Files are given as a flat list of entries whose keys are paths, e.g. "src/main.py". Folders are
 * the keys ending with "/", plus the folders that hold the other keys.
 */

const collator = new Intl.Collator(undefined, {numeric: true, sensitivity: "base"});

const isFolderKey = key => key.endsWith("/");

// The key of the folder that holds key, e.g. "a/" for "a/b.txt" and "a/b/", and "" for "b.txt"
export const parentFolderKey = key => {
  const path = isFolderKey(key) ? key.slice(0, -1) : key;
  return path.substring(0, path.lastIndexOf("/") + 1);
};

const nameFromKey = key => {
  const path = isFolderKey(key) ? key.slice(0, -1) : key;
  return path.substring(path.lastIndexOf("/") + 1);
};

// The folder that files would be added to with this item selected: the item itself if it is a
// folder, otherwise the folder that holds it
export const folderTarget = item => {
  if (!item) {
    return null;
  }
  return item.isFolder ? item.key : parentFolderKey(item.key);
};

// Folders first, then files, each in natural order by name. A new folder being named goes last.
const compareItems = (a, b) => {
  if (a.isFolder !== b.isFolder) {
    return a.isFolder ? -1 : 1;
  } else if (a.isDraft !== b.isDraft) {
    return a.isDraft ? 1 : -1;
  } else {
    return collator.compare(a.name, b.name);
  }
};

const makeItem = (entry, key) => ({
  ...entry,
  key,
  relativeKey: key,
  name: nameFromKey(key),
  isFolder: isFolderKey(key),
});

// Builds the tree of rows shown by the file manager, and a map from each row's key to its row
export function buildFileTree(files, {draftFolderKey = null, deletingKey = null} = {}) {
  const root = {subRows: []};
  const itemsByKey = new Map();

  const getFolder = key => {
    if (key === "") {
      return root;
    }
    if (!itemsByKey.has(key)) {
      const folder = {...makeItem({}, key), subRows: []};
      itemsByKey.set(key, folder);
      getFolder(parentFolderKey(key)).subRows.push(folder);
    }
    return itemsByKey.get(key);
  };

  files.forEach(entry => {
    if (isFolderKey(entry.key)) {
      Object.assign(getFolder(entry.key), entry);
    } else {
      const item = makeItem(entry, entry.key);
      itemsByKey.set(item.key, item);
      getFolder(parentFolderKey(item.key)).subRows.push(item);
    }
  });

  if (draftFolderKey !== null) {
    getFolder(parentFolderKey(draftFolderKey)).subRows.push({
      ...makeItem({}, draftFolderKey),
      isDraft: true,
    });
  }
  if (deletingKey !== null && itemsByKey.has(deletingKey)) {
    itemsByKey.get(deletingKey).isDeleting = true;
  }

  const sortItems = items => {
    items.sort(compareItems);
    items.forEach(item => item.subRows && sortItems(item.subRows));
    return items;
  };
  return {rows: sortItems(root.subRows), itemsByKey};
}
