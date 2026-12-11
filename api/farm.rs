use http::{Method, StatusCode};
use http_body_util::BodyExt;
use serde_json::{json, Value};
use std::env;
use vercel_runtime::{run, service_fn, Error, Request, Response, ResponseBody};

#[tokio::main]
async fn main() -> Result<(), Error> {
    run(service_fn(handler)).await
}

async fn handler(req: Request) -> Result<Response<ResponseBody>, Error> {
    let method = req.method().clone();
    if method != Method::GET && method != Method::POST {
        return json_response(StatusCode::METHOD_NOT_ALLOWED, json!({"error":"Method not allowed"}));
    }

    let bearer = req.headers()
        .get("authorization")
        .and_then(|value| value.to_str().ok())
        .filter(|value| value.starts_with("Bearer "))
        .map(str::to_owned);
    let Some(bearer) = bearer else {
        return json_response(StatusCode::UNAUTHORIZED, json!({"error":"Sign-in required"}));
    };

    let Ok(project_url) = env::var("SUPABASE_URL") else {
        return json_response(StatusCode::INTERNAL_SERVER_ERROR, json!({"error":"Server configuration missing"}));
    };
    let Ok(publishable_key) = env::var("SUPABASE_PUBLISHABLE_KEY") else {
        return json_response(StatusCode::INTERNAL_SERVER_ERROR, json!({"error":"Server configuration missing"}));
    };

    let base_url = project_url.trim_end_matches('/');
    let client = reqwest::Client::new();
    let upstream = match method {
        Method::GET => client.get(format!("{base_url}/rest/v1/farm_state?select=payload&limit=1")),
        Method::POST => {
            let body = match req.into_body().collect().await {
                Ok(body) => body.to_bytes(),
                Err(_) => return json_response(StatusCode::BAD_REQUEST, json!({"error":"Invalid request body"})),
            };
            if body.len() > 1_000_000 {
                return json_response(StatusCode::PAYLOAD_TOO_LARGE, json!({"error":"Request too large"}));
            }
            let payload: Value = match serde_json::from_slice::<Value>(&body) {
                Ok(value) if value.is_object() => value,
                _ => return json_response(StatusCode::BAD_REQUEST, json!({"error":"Expected a JSON object"})),
            };
            client.post(format!("{base_url}/rest/v1/farm_state?on_conflict=owner_id"))
                .header("Content-Type", "application/json")
                .header("Prefer", "resolution=merge-duplicates,return=minimal")
                .json(&json!({"payload": payload}))
        }
        _ => unreachable!(),
    };

    let response = match upstream
        .header("apikey", publishable_key)
        .header("Authorization", bearer)
        .send()
        .await
    {
        Ok(response) => response,
        Err(_) => return json_response(StatusCode::BAD_GATEWAY, json!({"error":"Database service unavailable"})),
    };
    let status = response.status();
    if !status.is_success() {
        return json_response(StatusCode::from_u16(status.as_u16()).unwrap_or(StatusCode::BAD_GATEWAY), json!({"error":"Database request rejected"}));
    }

    if method == Method::POST {
        return json_response(StatusCode::OK, json!({"saved":true}));
    }

    let rows: Value = match response.json().await {
        Ok(value) => value,
        Err(_) => return json_response(StatusCode::BAD_GATEWAY, json!({"error":"Invalid database response"})),
    };
    let payload = rows.as_array()
        .and_then(|rows| rows.first())
        .and_then(|row| row.get("payload"))
        .cloned()
        .unwrap_or_else(default_state);
    json_response(StatusCode::OK, payload)
}

fn default_state() -> Value {
    json!({
        "capacity": 10000,
        "initialPopulation": 10000,
        "currentSick": 0,
        "baseDead": 0,
        "baseStock": {"kecil":0,"sedang":0,"besar":0,"jumbo":0},
        "baseStockKg": 0,
        "dailyLogs": {},
        "productionLogs": [],
        "salesLogs": {},
        "healthLogs": {},
        "expenseLogs": {},
        "feedLogs": {}
    })
}

fn json_response(status: StatusCode, body: Value) -> Result<Response<ResponseBody>, Error> {
    let body = serde_json::to_string(&body)?;
    Ok(Response::builder()
        .status(status)
        .header("Content-Type", "application/json; charset=utf-8")
        .body(ResponseBody::from(body))?)
}
