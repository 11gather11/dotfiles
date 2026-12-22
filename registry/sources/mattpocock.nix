{
  pin = {
    type = "github";
    owner = "mattpocock";
    repo = "skills";
    branch = "main";
  };

  # agent-skills.nix selects single skills from here. The prefix keeps its tdd
  # and teach apart from t3-pstack's in the catalog.
  subdir = "skills";
  idPrefix = "mattpocock";
}
