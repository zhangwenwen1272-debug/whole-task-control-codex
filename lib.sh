#!/bin/sh

WTC_BEGIN_MARKER='<!-- WHOLE-TASK-CONTROL BEGIN (Codex root only) -->'
WTC_END_MARKER='<!-- WHOLE-TASK-CONTROL END -->'
WTC_MANAGED_FILE='.managed-by-whole-task-control'

wtc_validate_markers() {
  file=$1
  [ -f "$file" ] || return 0
  awk -v begin="$WTC_BEGIN_MARKER" -v end="$WTC_END_MARKER" '
    {
      marker_line = $0
      sub(/\r$/, "", marker_line)
    }
    marker_line == begin {
      begin_count++
      if (state != 0 || begin_count > 1) bad = 1
      state = 1
      next
    }
    marker_line == end {
      end_count++
      if (state != 1 || end_count > 1) bad = 1
      state = 2
      next
    }
    END {
      if (bad || begin_count != end_count || begin_count > 1 || (begin_count == 1 && state != 2)) exit 1
    }
  ' "$file"
}

wtc_rule_present() {
  file=$1
  [ -f "$file" ] || return 1
  awk -v begin="$WTC_BEGIN_MARKER" '
    { marker_line = $0; sub(/\r$/, "", marker_line); if (marker_line == begin) found = 1 }
    END { exit(found ? 0 : 1) }
  ' "$file"
}

wtc_strip_rule() {
  input=$1
  output=$2
  if [ ! -f "$input" ]; then
    : > "$output"
    return
  fi
  awk -v begin="$WTC_BEGIN_MARKER" -v end="$WTC_END_MARKER" '
    {
      marker_line = $0
      sub(/\r$/, "", marker_line)
    }
    marker_line == begin { skipping = 1; next }
    marker_line == end { skipping = 0; next }
    !skipping { print }
  ' "$input" > "$output"
}

wtc_snapshot() {
  backup_dir=$1
  operation=$2
  agents_file=$3
  skill_dir=$4
  include_agents=$5
  mkdir -p "$backup_dir"
  printf '%s\n' "$operation" > "$backup_dir/operation"
  printf '%s\n' "$include_agents" > "$backup_dir/agents-managed"
  if [ "$include_agents" = '1' ] && [ -f "$agents_file" ]; then
    cp "$agents_file" "$backup_dir/AGENTS.md"
    printf '%s\n' '1' > "$backup_dir/agents-existed"
  else
    printf '%s\n' '0' > "$backup_dir/agents-existed"
  fi
  if [ -d "$skill_dir" ]; then
    cp -R "$skill_dir" "$backup_dir/whole-task-control-original"
    printf '%s\n' '1' > "$backup_dir/skill-existed"
  else
    printf '%s\n' '0' > "$backup_dir/skill-existed"
  fi
}

wtc_validate_installed_skill() {
  skill_dir=$1
  [ -f "$skill_dir/SKILL.md" ] && [ -f "$skill_dir/agents/openai.yaml" ] && [ -f "$skill_dir/$WTC_MANAGED_FILE" ]
}

wtc_validate_pointer_path() {
  pointer_file=$1
  if [ -e "$pointer_file" ] && [ ! -f "$pointer_file" ]; then
    echo '操作停止：最近备份指针已存在但不是普通文件。未修改任何文件。' >&2
    return 1
  fi
}

wtc_validate_pointer() {
  pointer_file=$1
  expected=$2
  [ -f "$pointer_file" ] || return 1
  actual=$(sed -n '1p' "$pointer_file")
  [ "$actual" = "$expected" ]
}

wtc_snapshot_pointer() {
  backup_dir=$1
  pointer_file=$2
  if [ -f "$pointer_file" ]; then
    cp "$pointer_file" "$backup_dir/last-backup-pointer"
    printf '%s\n' '1' > "$backup_dir/pointer-existed"
  else
    printf '%s\n' '0' > "$backup_dir/pointer-existed"
  fi
}

wtc_restore_snapshot() {
  backup_dir=$1
  agents_file=$2
  skill_dir=$3
  if [ -f "$backup_dir/agents-managed" ]; then
    agents_managed=$(sed -n '1p' "$backup_dir/agents-managed")
  else
    agents_managed=1
  fi
  agents_existed=$(sed -n '1p' "$backup_dir/agents-existed")
  skill_existed=$(sed -n '1p' "$backup_dir/skill-existed")

  rm -rf "$skill_dir"
  if [ "$skill_existed" = '1' ]; then
    mkdir -p "$(dirname -- "$skill_dir")"
    cp -R "$backup_dir/whole-task-control-original" "$skill_dir"
  fi

  if [ "$agents_managed" = '1' ]; then
    if [ "$agents_existed" = '1' ]; then
      cp "$backup_dir/AGENTS.md" "$agents_file"
    else
      rm -f "$agents_file"
    fi
  fi
}

wtc_restore_pointer() {
  backup_dir=$1
  pointer_file=$2
  [ -f "$backup_dir/pointer-existed" ] || return 0
  pointer_existed=$(sed -n '1p' "$backup_dir/pointer-existed")
  if [ "$pointer_existed" = '1' ]; then
    cp "$backup_dir/last-backup-pointer" "$pointer_file"
  else
    rm -f "$pointer_file"
  fi
}

wtc_new_backup_dir() {
  backup_root=$1
  operation=$2
  stamp=$(date '+%Y%m%d-%H%M%S')
  candidate="$backup_root/$stamp-$$-$operation"
  suffix=0
  while [ -e "$candidate" ]; do
    suffix=$((suffix + 1))
    candidate="$backup_root/$stamp-$$-$operation-$suffix"
  done
  printf '%s\n' "$candidate"
}

wtc_write_last_backup() {
  codex_home=$1
  backup_dir=$2
  pointer_tmp="$codex_home/.whole-task-control-last-backup.$$"
  printf '%s\n' "$backup_dir" > "$pointer_tmp"
  mv "$pointer_tmp" "$codex_home/whole-task-control-last-backup"
}
