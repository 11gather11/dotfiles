{
  pin = {
    type = "github";
    owner = "chhoumann";
    repo = "t3-pstack";
    branch = "main";
  };

  # Pinned for the plugin agent-skills.nix links whole; no skill from it is
  # selected here. The prefix keeps its tdd and teach apart from mattpocock's
  # in the catalog.
  subdir = "plugins/pstack/skills";
  idPrefix = "t3-pstack";
}
