# For a box's config: pi starts with basalt on lorian. pi writes
# settings.json, so the box copies it in once; models.json stays as declared.
{ config, pkgs, ... }:

let
  user = config.services.dccc.user;
  group = config.users.users.${user}.group;
  home = "/home/${user}";

  piSettings = pkgs.writeText "pi-settings.json" (builtins.toJSON {
    defaultProvider = "basalt@lorian";
    defaultModel = "DeepSeek-V4.1-Flash-1017 UD-IQ2_XXS";
    defaultThinkingLevel = "high";
  });
  piModels = pkgs.writeText "pi-models.json" (builtins.toJSON {
    providers."basalt@lorian" = {
      baseUrl = "http://10.77.1.128:11081/v1";
      api = "openai-completions";
      apiKey = "basalt";
      compat = {
        supportsDeveloperRole = false;
        supportsStore = false;
        maxTokensField = "max_tokens";
        thinkingFormat = "openai";
      };
      models = [{
        id = "DeepSeek-V4.1-Flash-1017 UD-IQ2_XXS";
        name = "DeepSeek V4.1 Flash 1017 (Lorian Basalt)";
        reasoning = true;
        input = [ "text" ];
        contextWindow = 524288;
        maxTokens = 16384;
        # basalt takes low (50), high (75), and max (100); medium is high.
        thinkingLevelMap = { off = "none"; minimal = "low"; xhigh = "max"; max = "max"; };
        cost = { input = 0; output = 0; cacheRead = 0; cacheWrite = 0; };
      }];
    };
  });

in {
  systemd.tmpfiles.rules = [
    "d ${home}/.pi 0755 ${user} ${group} -"
    "d ${home}/.pi/agent 0755 ${user} ${group} -"
    "C ${home}/.pi/agent/settings.json 0644 ${user} ${group} - ${piSettings}"
    "L+ ${home}/.pi/agent/models.json - - - - ${piModels}"
  ];
}
