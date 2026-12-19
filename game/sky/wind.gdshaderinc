global uniform vec4 highland_wind;
global uniform float highland_rain;
#define AIR_TIME (highland_wind.z < 0.0 ? TIME : highland_wind.z)
#define BREEZE vec3(highland_wind.x,0.,highland_wind.y)
