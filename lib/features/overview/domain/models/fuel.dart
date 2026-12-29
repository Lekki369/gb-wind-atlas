/// A generation type shown in the app, with the Elexon codes it combines.
enum Fuel {
  wind('Wind', ['WIND']),
  gas('Gas', ['CCGT', 'OCGT']),
  nuclear('Nuclear', ['NUCLEAR']),
  biomass('Biomass', ['BIOMASS']),
  hydro('Hydro', ['NPSHYD']),
  pumpedStorage('Pumped storage', ['PS']),
  coal('Coal', ['COAL']),
  oil('Oil', ['OIL']),
  other('Other', ['OTHER']);

  const Fuel(this.label, this.codes);

  final String label;
  final List<String> codes;
}
