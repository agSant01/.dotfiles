function opusmax() {
  local session_name="$1"
  local base_flags=(
    --model opus
    --remote-control
  )

  if [[ -z "$session_name" ]]; then
    claude "${base_flags[@]}"
  elif [[ "$2" == "--resume" ]]; then
    claude "${base_flags[@]}" --resume "$session_name"
  else
    claude "${base_flags[@]}" --name "$session_name"
  fi
}
