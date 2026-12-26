// Turns a list site setting into the choices for a dropdown. `current` is added
// when it is no longer in the list, so the dropdown can still show it.
export function registryOptions(setting, current) {
  const options = (setting || "").split("|").filter(Boolean);

  if (current && !options.includes(current)) {
    options.push(current);
  }

  return options;
}
