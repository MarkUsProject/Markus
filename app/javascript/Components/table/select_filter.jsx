import React from "react";

// The filter's options are the column's meta.filterOptions, a list of {value, text} objects, if it
// has them, and otherwise the values in the column. Each option shows the number of rows it matches.
export default function SelectFilter({column, filterValue, facetedUniqueValues, headerId}) {
  const filterOptions = column.columnDef.meta?.filterOptions;

  const options = React.useMemo(() => {
    if (filterOptions) {
      const filterFn = column.getFilterFn();
      // The rows that match the other columns' filters
      const rows = column.getFacetedRowModel().rows;
      return filterOptions.map(({value, text}) => ({
        value,
        text,
        count: rows.filter(row => filterFn(row, column.id, value, () => {})).length,
      }));
    }
    return Array.from(facetedUniqueValues.keys())
      .filter(value => value !== "")
      .sort()
      .map(value => ({value, text: value, count: facetedUniqueValues.get(value)}));
    // facetedUniqueValues changes whenever the rows that match the other columns' filters change
  }, [column, filterOptions, facetedUniqueValues]);

  const totalRowCount = React.useMemo(() => {
    return [...(facetedUniqueValues.values() || [])].reduce((sum, count) => sum + count, 0);
  }, [facetedUniqueValues]);

  return (
    <select
      onChange={e => column.setFilterValue(e.target.value)}
      value={filterValue?.toString() || ""}
      style={{width: "100%"}}
      aria-labelledby={headerId}
    >
      <option value="">All ({totalRowCount})</option>
      {options.map(({value, text, count}) => (
        <option value={value} key={value}>
          {text} ({count.toString()})
        </option>
      ))}
    </select>
  );
}
