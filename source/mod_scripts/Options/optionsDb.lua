-- Options > Special > Me 163B: what can be set, and the value it starts with.
local DbOption = require('Options.DbOption')
return {
    germanCockpit = DbOption.new():setValue(false):checkbox(),
    hints         = DbOption.new():setValue(true):checkbox(),
}
