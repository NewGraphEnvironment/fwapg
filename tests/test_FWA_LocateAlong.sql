-- https://github.com/smnorris/fwapg/issues/81
select st_astext(postgisftw.fwa_locatealong(356493192, 340.150635772625)) = 'POINT ZM (1595887.8029999994 515210.8049999997 442.00600000005215 340.150635772625)';

-- a measure at the rounded end of a segment (segment 139051606 ends at 1153.6400063, 139051732 starts at 1153.6404458)
select (
  select count(*) from whse_basemapping.fwa_locatealong(360611439, 1153.64)
) = 1 is true;

-- a measure between the end of one segment and the start of the next returns the end of the lower segment
select (
  select st_astext(geom) from whse_basemapping.fwa_locatealong(356360570, 14040.0053)
) = (
  select st_astext(st_endpoint(geom)) from whse_basemapping.fwa_stream_networks_sp where linear_feature_id = 703862843
) is true;

-- a measure at the start of a segment returns that start
select (
  select st_astext(geom) from whse_basemapping.fwa_locatealong(356360570, 14040.0058125527)
) = (
  select st_astext(st_startpoint(geom)) from whse_basemapping.fwa_stream_networks_sp where linear_feature_id = 703862887
) is true;

-- the head of a stream
select (
  select count(*) from whse_basemapping.fwa_locatealong(356067104, 143.22395295247208)
) = 1 is true;

-- nothing is returned 1m past the head
select (
  select count(*) from whse_basemapping.fwa_locatealong(356067104, 144.22395295247208)
) = 0 is true;

-- the start of a segment, rounded to just below that start (12.7759023)
select (
  select count(*) from whse_basemapping.fwa_locatealong(356300002, 12.7759)
) = 1 is true;

-- a break in a stream (559.5068585 to 595.156957) - a point within 1cm of the lower end, nothing beyond that
select (
  select count(*) from whse_basemapping.fwa_locatealong(359011510, 559.516)
) = 1 is true;

select (
  select count(*) from whse_basemapping.fwa_locatealong(359011510, 559.52)
) = 0 is true;

-- a stream that starts above 0 (1399.2315) - a point within 1cm below the start, nothing beyond that
select (
  select count(*) from whse_basemapping.fwa_locatealong(356457664, 1399.23)
) = 1 is true;

select (
  select count(*) from whse_basemapping.fwa_locatealong(356457664, 1399.22)
) = 0 is true;

-- both schemas return the same point
select (
  select st_astext(geom) from postgisftw.fwa_locatealong(360611439, 1153.64)
) = (
  select st_astext(geom) from whse_basemapping.fwa_locatealong(360611439, 1153.64)
) is true;
