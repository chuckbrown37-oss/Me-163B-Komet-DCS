// Stand-in for DCS's CockpitBase.dll in check_clicks.py: keeps the values the flight model hands to the cockpit.
#include <map>
#include <string>
static std::map<std::string, double> values;
extern "C" __declspec(dllexport) void* ed_cockpit_get_parameter_handle(const char* n) { return &values[n]; }
extern "C" __declspec(dllexport) void ed_cockpit_update_parameter_with_number(void* h, double v) { *static_cast<double*>(h) = v; }
extern "C" __declspec(dllexport) double read_value(const char* n) { return values[n]; }
