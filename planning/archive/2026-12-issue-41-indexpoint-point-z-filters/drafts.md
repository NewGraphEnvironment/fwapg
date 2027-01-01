# Drafts (#41)

Not posted. Each goes out only once its text is approved and #71's order reaches it, the first before the second. Shape as in `smnorris/fwapg#204` and `smnorris/fwapg#205`: a comment on the open issue with the change as a diff on `schema.sql`, and a matching pull request with the migration.

## 1. The point keeps z and m

### Comment on `smnorris/fwapg#161`

> `FWA_IndexPoint` can return a PointZM, with the z and m of the stream:
>
> ```sql
> SELECT ST_AsText(geom, 2) FROM postgisftw.FWA_IndexPoint(804254.4, 1591269.4, 3005);
> -- now:  POINT(804254.66 1591269.42)
> -- with: POINT ZM (804254.66 1591269.42 874.64 1885.06)
> ```
>
> `ST_LineMerge` and `ST_ClosestPoint` both drop the m, so this interpolates the point on the stream geometry instead, at the location of the closest point. As a diff on `schema.sql`:
>
> ```diff
> @@ -2404,5 +2404,8 @@
>      ROUND(distance_to_stream::numeric, 3) AS distance_to_stream,
>      bc_ind,
> -    ST_ClosestPoint(stream_geom, pt_geom) as geom
> +    ST_LineInterpolatePoint(stream_geom,
> +      ST_LineLocatePoint(stream_geom,
> +        ST_ClosestPoint(stream_geom, pt_geom))
> +    ) as geom
>  FROM
>  (
> @@ -2429,5 +2432,5 @@
>                  length_metre,
>                  downstream_route_measure,
> -                ST_LineMerge(str.geom) as stream_geom,
> +                str.geom as stream_geom,
>                  pt.geom as pt_geom,
>                  ST_Distance(str.geom, pt.geom) as distance_to_stream,
> ```
>
> No other column changes. On 14,640 rows (2,933 random points, up to 5 streams each) all other values are identical, and the point moves by less than 1e-9 m.
>
> Three things to know:
>
> - writing the point to a 2D column now errors, and needs `ST_Force2D(geom)`. The example in `docs/01_usage.md` does this
> - coordinates from the web service include the z
> - `downstream_route_measure` is still calculated from `length_metre`, so it can differ from the m of the point. The difference is less than 1cm, except on two segments where `length_metre` does not match the geometry (`linear_feature_id` 111006060 by up to 175m, 831802657 by up to 82m)
>
> The same change as a migration, with tests, is #<pull request>.
>
> 🤖 Generated with [Claude Code](https://claude.com/claude-code)

### Pull request

Branch `indexpoint-point-z`. Title: `FWA_IndexPoint - return a PointZM with the z and m of the stream`

> For #161. The point is interpolated on the stream geometry, so it keeps the z and m. No other column changes, and the signature is the same.
>
> Writing the point to a 2D column now needs `ST_Force2D`. The m of the point can differ from `downstream_route_measure`, because that is still calculated from `length_metre`. The difference is less than 1cm, except on two segments where `length_metre` does not match the geometry.
>
> Added cases to `tests/test_FWA_IndexPoint.sql` and updated the docs. The Sooke River example in the docs and README printed an older measure (350.253, the function already returned 350.300), so that is updated too.
>
> 🤖 Generated with [Claude Code](https://claude.com/claude-code)

## 2. The stream filters

### Comment on `smnorris/fwapg#86`

> Here are `include_disconnected` and `include_null_localcodes` as described above. Both default to true, and the results are then the same as before. `match_type`, a better `bc_ind` and a marine flag are not part of this.
>
> ```sql
> -- the nearest segment of this stream has no local code
> SELECT linear_feature_id, localcode_ltree, distance_to_stream
> FROM postgisftw.FWA_IndexPoint(1092971.0, 1530851.3, 3005, 5000, 5)
> WHERE blue_line_key = 359010948;
> -- 44074764 |  | 0.005
>
> -- exclude those, and the stream is returned on its nearest segment that has one
> SELECT linear_feature_id, localcode_ltree, distance_to_stream
> FROM postgisftw.FWA_IndexPoint(1092971.0, 1530851.3, 3005, 5000, 5, include_null_localcodes => false)
> WHERE blue_line_key = 359010948;
> -- 44074564 | 200.692231.356329.844026 | 144.906
> ```
>
> The filters are applied before finding the nearest segment of each stream. Filtering the output instead drops the whole stream: 26 streams in a sample of 2,933 points, up to 5 streams each.
>
> The main part as a diff on `schema.sql` (the signatures and comments change too, and the `postgisftw` function passes both options on):
>
> ```diff
> @@ -2378,17 +2378,13 @@
>
>  (
>      SELECT
> -      p.geom,
> -      CASE
> -        WHEN wsg.watershed_group_code is NULL THEN False
> -        ELSE True
> -      END as bc_ind
> -    FROM
> -    (
> -        SELECT $1 as geom
> -    ) p
> -    LEFT OUTER JOIN whse_basemapping.fwa_watershed_groups_poly wsg
> -    ON ST_intersects(p.geom, wsg.geom)
> +      $1 as geom,
> +      -- a point on the boundary of two watershed groups intersects both, EXISTS ensures just one row is returned
> +      EXISTS (
> +        SELECT 1
> +        FROM whse_basemapping.fwa_watershed_groups_poly wsg
> +        WHERE ST_Intersects($1, wsg.geom)
> +      ) as bc_ind
>  )
>
>  SELECT
> @@ -2439,6 +2435,10 @@
>              pt
>              -- do not use 6010 lines, only return nearest stream inside BC
>              WHERE edge_type != 6010
> +            -- apply filters before finding the nearest segment of each stream, so that a stream is still returned
> +            -- (on its nearest segment that passes) when its nearest segment is excluded
> +            AND ($4 OR NOT str.wscode_ltree <@ '999'::public.ltree)
> +            AND ($5 OR str.localcode_ltree IS NOT NULL)
>              ORDER BY str.geom <-> (select geom from pt)
>              LIMIT 100
>          ) AS f
> ```
>
> The `EXISTS` is a separate fix. A point exactly on the boundary of two watershed groups gave "more than one row returned by a subquery used as an expression".
>
> The signatures change, so the migration drops and recreates both functions. Any grants on them need to be put back, and `pg_featureserv` may need a restart.
>
> The same change as a migration, with tests, is #<pull request>.
>
> 🤖 Generated with [Claude Code](https://claude.com/claude-code)

### Pull request

Branch `indexpoint-stream-filters`, moved onto upstream's `main` once the first is merged (`task_plan.md`, "Owed at the end"). Title: `FWA_IndexPoint - options to exclude disconnected streams and null local codes`

> For #86. Adds `include_disconnected` and `include_null_localcodes` to `FWA_IndexPoint`. Both default to true, and the results are then the same as before (identical on 14,640 rows from 2,933 random points). They are applied before finding the nearest segment of each stream.
>
> Also fixes the error for a point exactly on the boundary of two watershed groups.
>
> The signatures change, so both functions are dropped and recreated. Any grants on them need to be put back, and `pg_featureserv` may need a restart.
>
> Added cases to `tests/test_FWA_IndexPoint.sql` and updated the docs.
>
> 🤖 Generated with [Claude Code](https://claude.com/claude-code)

## Where each number comes from

All in `findings.md`. 14,640 rows, identical, and the move under 1e-9 m (2.3e-10): "Built and measured 2026-12-31". The 26 streams: the same section. The 1 cm and the two segments: "Where `length_metre` is wrong". The printed outputs were read from the new functions in a rolled-back transaction.
