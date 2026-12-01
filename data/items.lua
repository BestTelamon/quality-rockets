-- Every building quality places the unconfigured selector; mining any variant
-- returns the ordinary silo item, so a mined silo requires a fresh selection.
data.raw.item["rocket-silo"].place_result = require("shared").selector
