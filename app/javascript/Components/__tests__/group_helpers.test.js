import {groupMatches, groupNameWithMembers} from "../Helpers/group_helpers";

describe("groupNameWithMembers", () => {
  it("lists the members' user names after the group's name", () => {
    expect(
      groupNameWithMembers("group_1", [
        ["c5anthei", false],
        ["c5bennet", false],
      ])
    ).toEqual("group_1 (c5anthei, c5bennet)");
  });

  it("lists the only member when their user name is not the group's name", () => {
    expect(groupNameWithMembers("group_1", [["c5anthei", false]])).toEqual("group_1 (c5anthei)");
  });

  it("does not repeat the group's name when it is the only member's user name", () => {
    expect(groupNameWithMembers("c5anthei", [["c5anthei", false]])).toEqual("c5anthei");
  });

  it.each([[[]], [undefined], [null]])("is only the group's name when members is %p", members => {
    expect(groupNameWithMembers("group_1", members)).toEqual("group_1");
  });
});

describe("groupMatches", () => {
  const group = {group_name: "Group_1", members: [["c8debuss", "Debussy", "Claude", false]]};

  it("matches the group's name and members' user names", () => {
    expect(groupMatches(group, "group_1", false)).toBe(true);
    expect(groupMatches(group, "C8DEB", false)).toBe(true);
    expect(groupMatches(group, "holst", false)).toBe(false);
  });

  it("respects case when caseSensitive is true", () => {
    expect(groupMatches(group, "Group_1", true)).toBe(true);
    expect(groupMatches(group, "group_1", true)).toBe(false);
    expect(groupMatches(group, "C8DEB", true)).toBe(false);
  });

  it("only matches the given number of names for each member", () => {
    expect(groupMatches(group, "claude", false)).toBe(false);
    expect(groupMatches(group, "claude", false, 3)).toBe(true);
    expect(groupMatches(group, "false", false, 3)).toBe(false);
  });

  it("only matches the group's name when there are no members", () => {
    expect(groupMatches({group_name: "group_1"}, "group", false)).toBe(true);
    expect(groupMatches({group_name: "group_1", members: []}, "c8", false)).toBe(false);
  });
});
