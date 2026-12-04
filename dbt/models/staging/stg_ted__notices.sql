-- One row per award notice, with the main attributes unpacked from the raw JSON.
--
-- Lot-level lists (winner values, tender values) are deliberately not paired up
-- here: the API flattens them and we cannot trust that they line up
-- (see docs/decision-log.md, "Source granularity").

with source as (

    select
        publication_number,
        payload,
        ingested_at
    from {{ source('raw', 'ted_award_notices') }}

),

unpacked as (

    select
        publication_number,
        payload,
        ingested_at,
        {{ jsonb_as_array("payload -> 'buyer-country'") }} as buyer_country_list,
        {{ jsonb_lang_array("payload -> 'buyer-name'") }}  as buyer_name_list,
        {{ jsonb_lang_array("payload -> 'winner-name'") }} as winner_name_list,
        {{ jsonb_as_array("payload -> 'winner-size'") }}   as winner_size_list,
        {{ jsonb_as_array("payload -> 'contract-nature'") }} as contract_nature_list,
        {{ jsonb_as_array("payload -> 'total-value-cur'") }} as currency_list,
        jsonb_array_length({{ jsonb_as_array("payload -> 'received-submissions-type-code'") }}) as submission_code_count,
        jsonb_array_length({{ jsonb_as_array("payload -> 'received-submissions-type-val'") }})  as submission_value_count
    from source

),

parsed as (

    select
        publication_number,
        {{ jsonb_first_text("payload -> 'notice-identifier'") }} as notice_identifier,
        left(payload ->> 'publication-date', 10)::date as publication_date,
        payload ->> 'notice-type'                      as notice_type,
        payload ->> 'procedure-identifier'             as procedure_identifier,
        {{ jsonb_first_text("payload -> 'procedure-type'") }}  as procedure_type,
        -- TED repeats the nature once per lot. Keep the distinct values.
        (
            select array_agg(distinct n order by n)
            from jsonb_array_elements_text(contract_nature_list) as t(n)
            where n is not null
        ) as contract_natures,

        -- Buyer. Joint purchases list several countries; final turns that into 'MULTI'.
        buyer_name_list ->> 0    as buyer_name,
        buyer_country_list ->> 0 as first_buyer_country_listed,
        (
            select array_agg(distinct c order by c)
            from jsonb_array_elements_text(buyer_country_list) as t(c)
        ) as buyer_countries,

        -- Winners. Names repeat once per lot, so count distinct names only.
        (
            select count(distinct w)
            from jsonb_array_elements_text(winner_name_list) as t(w)
        ) as distinct_winner_count,
        (
            select array_agg(distinct s order by s)
            from jsonb_array_elements_text(winner_size_list) as t(s)
        ) as winner_sizes,

        -- Value. NULL unless the JSON value is a real number.
        {{ jsonb_number("payload -> 'total-value'") }}         as total_value_raw,
        jsonb_typeof(payload -> 'total-value')                 as total_value_json_type,
        (
            select array_agg(distinct c order by c)
            from jsonb_array_elements_text(currency_list) as t(c)
            where c is not null
        ) as total_value_currencies,

        submission_code_count,
        submission_value_count,

        ingested_at
    from unpacked

),

final as (

    select
        publication_number,
        notice_identifier,
        -- A republished notice keeps its notice_identifier and gets a new publication number.
        -- Only the latest version is current: latest publication date, then highest number.
        row_number() over (
            partition by coalesce(notice_identifier, publication_number)
            order by publication_date desc, split_part(publication_number, '-', 1)::bigint desc
        ) = 1 as is_latest_version,
        publication_date,
        notice_type,
        procedure_identifier,
        procedure_type,
        -- One nature if the notice lists exactly one distinct nature, MIXED if several.
        case
            when cardinality(contract_natures) = 1 then contract_natures[1]
            when cardinality(contract_natures) > 1 then 'MIXED'
        end as contract_nature,
        buyer_name,
        -- One country if the notice lists exactly one. Joint purchases become 'MULTI'
        -- so that a Europe-wide contract is never counted as one country's spending.
        case
            when cardinality(buyer_countries) = 1 then buyer_countries[1]
            when cardinality(buyer_countries) > 1 then 'MULTI'
        end as buyer_country,
        buyer_countries,
        first_buyer_country_listed,
        coalesce(cardinality(buyer_countries), 0) > 1 as has_multiple_buyer_countries,
        distinct_winner_count,
        winner_sizes,
        -- NULL means "TED gave no size information", not "no SME won".
        case
            when winner_sizes is null then null
            -- 'sme' is TED's combined code for micro, small or medium (economic-operator-size code list).
            else winner_sizes && array['micro', 'small', 'medium', 'sme']
        end as has_sme_winner,
        case
            when winner_sizes is null then null
            else winner_sizes && array['large']
        end as has_large_winner,
        -- A contract value cannot be negative. TED documents -1 as the placeholder for
        -- unpublished values, so negatives become unknown. The original stays in total_value_raw.
        case when total_value_raw >= 0 then total_value_raw end as total_value,
        total_value_raw,
        total_value_json_type,
        -- One currency if all listed currencies agree, MULTI if the notice lists several.
        case
            when cardinality(total_value_currencies) = 1 then total_value_currencies[1]
            when cardinality(total_value_currencies) > 1 then 'MULTI'
        end as total_value_currency,
        -- Can the tender counts be tied to their type codes? Only 'aligned' notices can.
        case
            when submission_code_count = 0 and submission_value_count = 0 then 'none'
            when submission_code_count = 0 then 'counts_without_codes'
            when submission_value_count = 0 then 'codes_without_counts'
            when submission_code_count = submission_value_count then 'aligned'
            else 'length_mismatch'
        end as submission_lists_status,
        ingested_at
    from parsed

)

select * from final
