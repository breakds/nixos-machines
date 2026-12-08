{ pkgs, ... }:

{
  # The MF240 drops raw PDF jobs and fails CUPS' IPP Everywhere discovery.
  services.printing.drivers = [
    (pkgs.writeTextFile {
      name = "canon-mf240";
      destination = "/share/cups/drv/mf240.drv";
      text = builtins.readFile ./mf240.drv;
    })
  ];
  hardware.printers = {
    ensureDefaultPrinter = "mf240";
    ensurePrinters = map (name: {
      inherit name;
      deviceUri = "ipp://Canon9627a8.local:631/ipp/print";
      model = "drv:///mf240.drv/mf240.ppd";
      location = "Office";
    }) [ "mf240" "Canon_MF240_Series" ];
  };
}
