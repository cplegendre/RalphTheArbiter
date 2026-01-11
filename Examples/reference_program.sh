#!/bin/bash
count=0
for file; do
    if [ -f "$file" ]; then
        count=$(( $count + $(grep -v '^$' "$file" | wc -l) ))
    else
        echo "Error: $file is not a regular file." >&2
        exit 1
    fi
done
echo $count
