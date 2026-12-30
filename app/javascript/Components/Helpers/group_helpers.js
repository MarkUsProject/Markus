import {caseSensitiveIncludes} from "./table_helpers";

/**
 * @file
 * Provides helper functions for tables that display groups. Each of a group's members is
 * an array that starts with the member's user name.
 */

/**
 * The group's name, followed by its members' user names. The user names are left out if there
 * are no members, or if the only member has the same name as the group.
 */
export function groupNameWithMembers(groupName, members) {
  if (!members?.length || (members.length === 1 && members[0][0] === groupName)) {
    return groupName;
  }
  return `${groupName} (${members.map(member => member[0]).join(", ")})`;
}

/**
 * Whether the group's name or one of its members' names includes the search text.
 * memberNameCount is the number of names at the start of each member's array: 1 for only
 * the user name, or 3 if it is followed by the member's last and first names.
 */
export function groupMatches(group, searchText, caseSensitive, memberNameCount = 1) {
  const names = (group.members || []).flatMap(member => member.slice(0, memberNameCount));
  return [group.group_name, ...names].some(name =>
    caseSensitiveIncludes(name, searchText, caseSensitive)
  );
}
