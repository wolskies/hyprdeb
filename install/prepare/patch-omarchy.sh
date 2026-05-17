#!/bin/bash
# ==============================================================================
# Generic Omarchy Script Patcher for Debian
# ==============================================================================
# This script applies patches to Omarchy scripts to make them compatible with
# Debian. Patches are stored in install/prepare/patches/ directory.
#
# Patch file naming convention:
#   - Patch files should be named after the target script with .patch extension
#   - Example: nvidia.sh.patch patches install/config/hardware/nvidia.sh
#
# Patch file format:
#   - Each line is a sed command (without the 'sed -i' prefix)
#   - Empty lines and lines starting with # are ignored
#   - Variables like $OMARCHY_PATH are expanded when executed
# ==============================================================================

log_info "Patching Omarchy scripts for Debian compatibility..."

PATCHES_DIR="$HYPRDEB_INSTALL/prepare/patches"

if [ ! -d "$PATCHES_DIR" ]; then
  log_warning "Patches directory not found at $PATCHES_DIR"
  log_info "No Omarchy patches to apply"
  return 0
fi

if [ ! -d "$OMARCHY_PATH" ]; then
  log_error "Omarchy path not found at $OMARCHY_PATH"
  exit 1
fi

# Count patches applied
PATCHES_APPLIED=0
PATCHES_FAILED=0

# Iterate over all .patch files in the patches directory
for patch_file in "$PATCHES_DIR"/*.patch; do
  # Skip if no .patch files exist
  [ -e "$patch_file" ] || continue

  # Extract the target script name from patch filename
  # Example: nvidia.sh.patch -> install/config/hardware/nvidia.sh
  patch_basename=$(basename "$patch_file" .patch)

  # Determine the target script path based on patch metadata or convention
  # Read first line of patch file for target path
  target_script=""
  if [ -f "$patch_file" ]; then
    # Look for a TARGET: line in the patch file
    target_line=$(grep "^# TARGET:" "$patch_file" | head -1)
    if [ -n "$target_line" ]; then
      target_script="$OMARCHY_PATH/$(echo "$target_line" | sed 's/^# TARGET: *//')"
    fi
  fi

  # If no TARGET specified, skip this patch
  if [ -z "$target_script" ]; then
    log_warning "Skipping $patch_basename - no TARGET specified in patch file"
    continue
  fi

  # Check if target script exists
  if [ ! -f "$target_script" ]; then
    log_warning "Target script not found: $target_script"
    log_warning "Skipping patch: $(basename "$patch_file")"
    PATCHES_FAILED=$((PATCHES_FAILED + 1))
    continue
  fi

  log_info "Applying patch: $(basename "$patch_file") -> $(basename "$target_script")"

  # Create backup of original script
  if [ ! -f "${target_script}.original" ]; then
    cp "$target_script" "${target_script}.original"
  fi

  # Apply each sed command from the patch file
  patch_applied=false
  accumulated_cmd=""
  while IFS= read -r line || [[ -n "$line" ]]; do
    # Skip empty lines and comments (but NOT if we're accumulating a multiline command)
    if [[ -z "$accumulated_cmd" ]]; then
      [[ -z "$line" || "$line" =~ ^#.*$ ]] && continue
    else
      # If accumulating, only skip truly empty lines
      [[ -z "$line" ]] && continue
    fi

    # Check if line ends with backslash (multiline command)
    if [[ "$line" =~ \\\\$ ]]; then
      # Accumulate this line (including the backslash and newline)
      accumulated_cmd="${accumulated_cmd}${line}"$'\n'
      continue
    else
      # Last line of command (or single-line command)
      accumulated_cmd="${accumulated_cmd}${line}"
    fi

    # Execute the complete sed command
    if eval sed -i \"\$accumulated_cmd\" \"\$target_script\"; then
      patch_applied=true
    else
      log_error "Failed to apply sed command: ${accumulated_cmd:0:50}..."
      PATCHES_FAILED=$((PATCHES_FAILED + 1))
      # Restore from backup
      if [ -f "${target_script}.original" ]; then
        cp "${target_script}.original" "$target_script"
      fi
      break
    fi

    # Reset for next command
    accumulated_cmd=""
  done < "$patch_file"

  if [ "$patch_applied" = true ]; then
    PATCHES_APPLIED=$((PATCHES_APPLIED + 1))
    log_success "Patch applied: $(basename "$patch_file")"
  fi
done

if [ $PATCHES_APPLIED -gt 0 ]; then
  log_success "Applied $PATCHES_APPLIED Omarchy patch(es) for Debian"
fi

if [ $PATCHES_FAILED -gt 0 ]; then
  log_warning "$PATCHES_FAILED patch(es) failed or skipped"
fi

log_success "Omarchy patching complete"
