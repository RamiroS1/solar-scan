-- Primera migración: catálogo público y caché de servicios externos.
-- La app lee el catálogo. Las cachés las escriben las Edge Functions con la llave de servicio.

create table public.panels (
  id text primary key,
  verification text not null,
  data jsonb not null
);

create table public.inverters (
  id text primary key,
  verification text not null,
  data jsonb not null
);

create table public.batteries (
  id text primary key,
  verification text not null,
  data jsonb not null
);

create table public.load_presets (
  id text primary key,
  verification text not null,
  data jsonb not null
);

create table public.irradiance_cache (
  key text primary key,
  ghi double precision[] not null,
  temp double precision[] not null,
  source text not null,
  fetched_at timestamptz not null
);

create table public.geocode_cache (
  query text primary key,
  latitude double precision not null,
  longitude double precision not null,
  label text not null,
  fetched_at timestamptz not null
);

alter table public.panels enable row level security;
alter table public.inverters enable row level security;
alter table public.batteries enable row level security;
alter table public.load_presets enable row level security;
alter table public.irradiance_cache enable row level security;
alter table public.geocode_cache enable row level security;

create policy panels_read on public.panels for select to anon, authenticated using (true);
create policy inverters_read on public.inverters for select to anon, authenticated using (true);
create policy batteries_read on public.batteries for select to anon, authenticated using (true);
create policy load_presets_read on public.load_presets for select to anon, authenticated using (true);

insert into public.panels (id, verification, data) values ('trina450', 'verificado', '{"id":"trina450","brand":"Trina","model":"Vertex S+ TSM-NEG9R.25 450W","widthM":1.134,"heightM":1.762,"wp":450,"tempCoeff":-0.29,"tempCoeffVoc":-0.24,"tempCoeffIsc":0.04,"noct":43,"efficiency":22.5,"voc":52.9,"isc":10.74,"vmp":44.6,"imp":10.09,"powerToleranceW":5,"firstYearDegradation":1,"annualDegradation":0.4,"cells":144,"weightKg":21,"datasheetUrl":"https://natec.com/wp-content/uploads/2024/03/Datasheet_Trina_Vertex-S_NEG9R.25_EN_2024_PA_EN.pdf","verifiedOn":"2026-12-01","verification":"verificado"}'::jsonb);
insert into public.panels (id, verification, data) values ('jinko580', 'verificado', '{"id":"jinko580","brand":"Jinko","model":"Tiger Neo JKM580N-72HL4-(V) 580W","widthM":1.134,"heightM":2.278,"wp":580,"tempCoeff":-0.29,"tempCoeffVoc":-0.25,"tempCoeffIsc":0.045,"efficiency":22.45,"voc":52.31,"isc":14.01,"vmp":43.35,"imp":13.38,"cells":144,"weightKg":27,"datasheetUrl":"https://new.jinkosolar.eu/wp-content/uploads/2024/11/Neo-Green-Mono-72-HC.pdf","verifiedOn":"2026-12-01","verification":"verificado"}'::jsonb);
insert into public.panels (id, verification, data) values ('longi590', 'verificado', '{"id":"longi590","brand":"LONGi","model":"Hi-MO 6 LR5-72HTH-590M","widthM":1.134,"heightM":2.278,"wp":590,"tempCoeff":-0.29,"tempCoeffVoc":-0.23,"tempCoeffIsc":0.05,"noct":45,"efficiency":22.8,"voc":52.51,"isc":14.33,"vmp":44.36,"imp":13.31,"firstYearDegradation":1.5,"annualDegradation":0.4,"cells":144,"weightKg":27.2,"datasheetUrl":"https://www.wccsolar.net/wp-content/uploads/2025/03/LONGI-himo-6-590w-600w.pdf","verifiedOn":"2026-12-01","verification":"verificado"}'::jsonb);
insert into public.panels (id, verification, data) values ('canadian550', 'verificado', '{"id":"canadian550","brand":"Canadian Solar","model":"HiKu6 CS6W-550MS","widthM":1.134,"heightM":2.278,"wp":550,"tempCoeff":-0.34,"tempCoeffVoc":-0.26,"tempCoeffIsc":0.05,"efficiency":21.3,"voc":49.6,"isc":14,"vmp":41.7,"imp":13.2,"powerToleranceW":10,"cells":144,"weightKg":27.6,"datasheetUrl":"https://www.canadiansolar.com/na/wp-content/uploads/sites/3/2026/01/CS-Datasheet-HiKu6_CS6W-MS_v2.7_EN-2278mm.pdf","verifiedOn":"2026-12-01","verification":"verificado"}'::jsonb);
insert into public.inverters (id, verification, data) values ('fronius5', 'verificado', '{"id":"fronius5","brand":"Fronius","model":"Primo 5.0-1","acKw":5,"acKwMax":5,"maxDcVoltage":1000,"mpptMinV":240,"mpptMaxV":800,"startupVoltage":80,"maxInputCurrentA":12,"mpptCount":2,"inputsPerMppt":2,"efficiency":98.1,"outputVoltage":"220/230 V","phases":1,"datasheetUrl":"https://www.fronius.com/en/help-center/solar-energy/products/solar-inverters/snapinverter-symo-primo-eco-/primo/fronius-primo-5-0-1-wlanlanwebserver","verifiedOn":"2026-12-01","verification":"verificado"}'::jsonb);
insert into public.inverters (id, verification, data) values ('fronius8', 'verificado', '{"id":"fronius8","brand":"Fronius","model":"Primo 8.2-1","acKw":8.2,"acKwMax":8.2,"maxDcVoltage":1000,"mpptMinV":270,"mpptMaxV":800,"startupVoltage":80,"maxInputCurrentA":18,"mpptCount":2,"inputsPerMppt":2,"efficiency":98.1,"outputVoltage":"220/230 V","phases":1,"datasheetUrl":"https://www.fronius.com/en-au/australia/solar-energy/installers-partners/technical-data/all-products/inverters/fronius-primo/fronius-primo-8-2-1","verifiedOn":"2026-12-01","verification":"verificado"}'::jsonb);
insert into public.inverters (id, verification, data) values ('huawei10', 'verificado', '{"id":"huawei10","brand":"Huawei","model":"SUN2000-10KTL-M1","acKw":10,"acKwMax":11,"maxDcVoltage":1100,"mpptMinV":140,"mpptMaxV":980,"startupVoltage":200,"maxInputCurrentA":13.5,"mpptCount":2,"inputsPerMppt":1,"efficiency":98.6,"outputVoltage":"220/380 V o 230/400 V","phases":3,"datasheetUrl":"https://solar.huawei.com/-/media/Solar/datasheet/SUN2000-3_4_5_6_8_10KTL-M1_High_Current_Version.pdf","verifiedOn":"2026-12-01","verification":"verificado"}'::jsonb);
insert into public.inverters (id, verification, data) values ('huawei15', 'verificado', '{"id":"huawei15","brand":"Huawei","model":"SUN2000-15KTL-M0","acKw":15,"maxDcVoltage":1080,"mpptMinV":380,"mpptMaxV":850,"startupVoltage":200,"maxInputCurrentA":22,"mpptCount":2,"inputsPerMppt":2,"efficiency":98.65,"outputVoltage":"220/380 V o 230/400 V","phases":3,"datasheetUrl":"https://support.huawei.com/enterprise/en/doc/EDOC1100083281/368fcb28/technical-data","verifiedOn":"2026-12-01","verification":"verificado"}'::jsonb);
insert into public.inverters (id, verification, data) values ('solaredge12', 'verificado', '{"id":"solaredge12","brand":"SolarEdge","model":"SE12.5K","acKw":12.5,"acKwMax":12.5,"maxDcVoltage":1000,"maxInputCurrentA":21,"efficiency":98,"outputVoltage":"400/230 V","phases":3,"datasheetUrl":"https://www.solaredge.com/sites/default/files/se-three-phase-inverter-setapp-datasheet.pdf","verifiedOn":"2026-12-01","verification":"verificado"}'::jsonb);
insert into public.inverters (id, verification, data) values ('solaredge20', 'verificado', '{"id":"solaredge20","brand":"SolarEdge","model":"SE20K","acKw":19.9,"acKwMax":19.9,"maxDcVoltage":1000,"maxInputCurrentA":29,"efficiency":98,"outputVoltage":"400/230 V","phases":3,"datasheetUrl":"https://minisite.solaredge.com/hubfs/T%C5%99%C3%ADf%C3%A1zov%C3%BD%20m%C4%9Bni%C4%8D%20SE12.5K-SE20K_CZ.pdf","verifiedOn":"2026-12-01","verification":"verificado"}'::jsonb);
insert into public.batteries (id, verification, data) values ('byd10', 'sin verificar', '{"id":"byd10","brand":"BYD","model":"Battery-Box Premium HVS 10.2","capacityKwh":10.2,"price":4200000,"verification":"sin verificar"}'::jsonb);
insert into public.batteries (id, verification, data) values ('tesla13', 'sin verificar', '{"id":"tesla13","brand":"Tesla","model":"Powerwall 2","capacityKwh":13.5,"price":5800000,"verification":"sin verificar"}'::jsonb);
insert into public.batteries (id, verification, data) values ('lg16', 'sin verificar', '{"id":"lg16","brand":"LG","model":"RESU16H Prime","capacityKwh":16,"price":6500000,"verification":"sin verificar"}'::jsonb);
insert into public.load_presets (id, verification, data) values ('led', 'sin verificar', '{"id":"led","name":"Bombillo LED","watts":10,"hoursPerDay":5,"daysPerWeek":7,"source":"sin verificar"}'::jsonb);
insert into public.load_presets (id, verification, data) values ('tv', 'sin verificar', '{"id":"tv","name":"Televisor","watts":80,"hoursPerDay":4,"daysPerWeek":7,"source":"sin verificar"}'::jsonb);
insert into public.load_presets (id, verification, data) values ('fridge', 'sin verificar', '{"id":"fridge","name":"Nevera","watts":150,"hoursPerDay":8,"daysPerWeek":7,"source":"sin verificar"}'::jsonb);
insert into public.load_presets (id, verification, data) values ('ac', 'sin verificar', '{"id":"ac","name":"Aire acondicionado","watts":1200,"hoursPerDay":6,"daysPerWeek":7,"source":"sin verificar"}'::jsonb);
insert into public.load_presets (id, verification, data) values ('fan', 'sin verificar', '{"id":"fan","name":"Ventilador","watts":60,"hoursPerDay":8,"daysPerWeek":7,"source":"sin verificar"}'::jsonb);
insert into public.load_presets (id, verification, data) values ('washer', 'sin verificar', '{"id":"washer","name":"Lavadora","watts":500,"hoursPerDay":1,"daysPerWeek":3,"source":"sin verificar"}'::jsonb);
insert into public.load_presets (id, verification, data) values ('pc', 'sin verificar', '{"id":"pc","name":"Computador","watts":80,"hoursPerDay":8,"daysPerWeek":5,"source":"sin verificar"}'::jsonb);
